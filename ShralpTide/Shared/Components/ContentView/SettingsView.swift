//
//  SettingsView.swift
//  ShralpTide
//
//  In-app settings entry point. The system settings stay one tap away, but
//  Siri setup gets a discoverable home here.
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "–"
    }

    private var build: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "–"
    }

    var body: some View {
        NavigationStack {
            List {
                Section(header: Text("Siri")) {
                    ForEach(SiriShortcutDefinition.all, id: \.title) { definition in
                        SiriShortcutRow(definition: definition)
                    }
                }

                Section(header: Text("App Settings")) {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        HStack {
                            Text("Units, days, and legacy options")
                                .foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: "arrow.up.forward.app")
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section(header: Text("About")) {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text(version)
                            .foregroundStyle(.secondary)
                    }

                    HStack {
                        Text("Build")
                        Spacer()
                        Text(build)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
                .textSelection(.enabled)
            }
            .navigationTitle("Settings")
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
