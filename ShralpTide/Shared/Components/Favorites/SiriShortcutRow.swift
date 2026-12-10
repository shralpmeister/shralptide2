//
//  SiriShortcutRow.swift
//  ShralpTide
//
//  In-app entry points for recording custom Siri phrases such as
//  "What's the tide?" or "When's the next high tide?" using the same system
//  Add to Siri sheet as Dexcom. If a phrase is already added, the row edits
//  or removes it instead of adding a duplicate.
//

import Intents
import IntentsUI
import SwiftUI

struct SiriShortcutDefinition {
    let title: String
    let phrase: String
    let buildIntent: () -> INIntent
    let matches: (INIntent) -> Bool

    static let currentTide = SiriShortcutDefinition(
        title: "Current tide",
        phrase: "What's the tide",
        buildIntent: { TideReportIntent() },
        matches: { $0 is TideReportIntent }
    )

    static let nextHighTide = SiriShortcutDefinition(
        title: "Next high tide",
        phrase: "When's the next high tide",
        buildIntent: { NextHighTideIntent() },
        matches: { $0 is NextHighTideIntent }
    )

    static let nextLowTide = SiriShortcutDefinition(
        title: "Next low tide",
        phrase: "When's the next low tide",
        buildIntent: { NextLowTideIntent() },
        matches: { $0 is NextLowTideIntent }
    )

    static let nextTide = SiriShortcutDefinition(
        title: "Next tide",
        phrase: "When's the next tide",
        buildIntent: { NextTideIntent() },
        matches: { $0 is NextTideIntent }
    )

    static let tideAtTime = SiriShortcutDefinition(
        title: "Tide at a day and time",
        phrase: "Ask ShralpTide for the tide tomorrow at 3 PM",
        buildIntent: { TideAtTimeIntent() },
        matches: { $0 is TideAtTimeIntent }
    )

    static let all: [SiriShortcutDefinition] = [
        currentTide,
        nextHighTide,
        nextLowTide,
        nextTide,
        tideAtTime
    ]
}

struct SiriShortcutRow: View {
    let definition: SiriShortcutDefinition

    @State private var showingAddToSiri = false
    @State private var showingEdit = false
    @State private var existingShortcut: INVoiceShortcut?
    @State private var hasLoadedShortcut = false

    private var subtitle: String {
        if let phrase = existingShortcut?.invocationPhrase {
            return "Added — \(phrase)"
        }
        return "Add \"\(definition.phrase)\""
    }

    var body: some View {
        Button {
            guard hasLoadedShortcut else { return }
            if existingShortcut == nil {
                showingAddToSiri = true
            } else {
                showingEdit = true
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "waveform")
                    .font(.system(size: 20))

                VStack(alignment: .leading, spacing: 2) {
                    Text(definition.title)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showingAddToSiri, onDismiss: loadSavedShortcut) {
            AddToSiriView(definition: definition)
        }
        .sheet(isPresented: $showingEdit, onDismiss: loadSavedShortcut) {
            if let existingShortcut {
                EditVoiceShortcutView(voiceShortcut: existingShortcut)
            }
        }
        .onAppear(perform: loadSavedShortcut)
    }

    private func loadSavedShortcut() {
        INVoiceShortcutCenter.shared.getAllVoiceShortcuts { shortcuts, _ in
            let match = shortcuts?.first { shortcut in
                guard let intent = shortcut.shortcut.intent else { return false }
                return definition.matches(intent)
            }
            DispatchQueue.main.async {
                existingShortcut = match
                hasLoadedShortcut = true
            }
        }
    }
}

private struct AddToSiriView: UIViewControllerRepresentable {
    let definition: SiriShortcutDefinition

    func makeUIViewController(context: Context) -> UIViewController {
        let intent = definition.buildIntent()
        intent.suggestedInvocationPhrase = definition.phrase

        guard let shortcut = INShortcut(intent: intent) else {
            // A parameterized intent without the values it needs can't be
            // turned into a shortcut. Show a short explanation instead of
            // presenting an empty sheet.
            return UIHostingController(
                rootView: Text("This shortcut isn’t available right now.")
                    .font(.body)
                    .multilineTextAlignment(.center)
                    .padding()
            )
        }

        let controller = INUIAddVoiceShortcutViewController(shortcut: shortcut)
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator: NSObject, INUIAddVoiceShortcutViewControllerDelegate {
        func addVoiceShortcutViewController(
            _ controller: INUIAddVoiceShortcutViewController,
            didFinishWith voiceShortcut: INVoiceShortcut?,
            error: Error?
        ) {
            controller.dismiss(animated: true)
        }

        func addVoiceShortcutViewControllerDidCancel(
            _ controller: INUIAddVoiceShortcutViewController
        ) {
            controller.dismiss(animated: true)
        }
    }
}

private struct EditVoiceShortcutView: UIViewControllerRepresentable {
    let voiceShortcut: INVoiceShortcut

    func makeUIViewController(context: Context) -> UIViewController {
        let controller = INUIEditVoiceShortcutViewController(voiceShortcut: voiceShortcut)
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator: NSObject, INUIEditVoiceShortcutViewControllerDelegate {
        func editVoiceShortcutViewController(
            _ controller: INUIEditVoiceShortcutViewController,
            didUpdate voiceShortcut: INVoiceShortcut?,
            error: Error?
        ) {
            controller.dismiss(animated: true)
        }

        func editVoiceShortcutViewController(
            _ controller: INUIEditVoiceShortcutViewController,
            didDeleteVoiceShortcutWithIdentifier deletedVoiceShortcutIdentifier: UUID
        ) {
            controller.dismiss(animated: true)
        }

        func editVoiceShortcutViewControllerDidCancel(
            _ controller: INUIEditVoiceShortcutViewController
        ) {
            controller.dismiss(animated: true)
        }
    }
}
