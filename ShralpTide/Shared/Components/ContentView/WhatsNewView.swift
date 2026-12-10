//
//  WhatsNewView.swift
//  ShralpTide
//
//  One-time feature sheet after an update. Keep this short and bump
//  WhatsNew.currentID only when there is something genuinely new to show.
//

import SwiftUI

enum WhatsNew {
    /// Bump this when the What's New sheet should appear again.
    static let currentID = "2026-refresh"
}

struct WhatsNewView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("A few things you can do with ShralpTide now.")
                            .font(.headline)
                        Text("You can close this and find everything again in Settings.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Section(header: Text("Ask Siri for the tide")) {
                    ForEach(SiriShortcutDefinition.all, id: \.title) { definition in
                        SiriShortcutRow(definition: definition)
                    }
                }

                Section(header: Text("Tide on the Lock Screen")) {
                    Text(
                        "Long-press the Lock Screen, tap Customize, then add a "
                            + "ShralpTide widget. The circular gauge shows the low on "
                            + "the left, the high on the right, and the current level "
                            + "between them."
                    )
                }

                Section(header: Text("On Apple Watch")) {
                    Text(
                        "Add a ShralpTide complication to your watch face, or add "
                            + "Tide Now to the Smart Stack. The watch widget follows the "
                            + "station selected in the watch app."
                    )
                    Text(
                        "Complications were rebuilt for the new widget system. If an "
                            + "old ShralpTide complication looks blank, remove it from "
                            + "the watch face and add it again."
                    )
                }
            }
            .navigationTitle("What's New")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}
