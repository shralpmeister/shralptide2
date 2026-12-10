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
    static let currentID = "4.2.0"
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
                        Text(
                            "You can close this at any time; the Siri shortcuts "
                                + "stay available in Settings."
                        )
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Section(header: Text("Ask Siri for the tide")) {
                    Text(
                        "Add the phrases you want, then ask about now or a "
                            + "specific day and time."
                    )
                    ForEach(SiriShortcutDefinition.all, id: \.title) { definition in
                        SiriShortcutRow(definition: definition)
                    }
                    Text(
                        "Siri reserves plain “what’s the tide” questions for its own "
                            + "answer, so name the app: “Ask ShralpTide for the tide "
                            + "tomorrow at 7 AM.”"
                    )
                }

                Section(header: Text("Tide on the Lock Screen")) {
                    Text(
                        "Long-press the Lock Screen, tap Customize, then add a "
                            + "ShralpTide widget. The circular gauge shows the low on "
                            + "the left, the high on the right, and the current level "
                            + "between them."
                    )
                    Text(
                        "The widget keeps itself current in the background, so it "
                            + "doesn't need the app open to follow the tide."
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

                Section(header: Text("Favorites and Settings")) {
                    Text(
                        "The favorites list now matches the rest of the app: tap a "
                            + "station to use it, swipe to remove one, and add stations "
                            + "from the map or a region list. Settings shows the app "
                            + "version and build, which you can copy when reporting a "
                            + "problem."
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
