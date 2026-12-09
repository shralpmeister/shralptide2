//
//  FavoritesView.swift
//  SwiftTides
//
//  Created by Michael Parlee on 1/11/21.
//

import MapKit
import ShralpTideFramework
import SwiftUI

/// Favorites sheet, styled like the in-app settings sheet: a standard
/// navigation stack with grouped sections, so stations, Siri setup, and
/// adding a station all read as one list instead of a dark custom surface.
struct FavoritesListView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var config: ConfigHelper
    @Environment(\.appStateInteractor) private var interactor: AppStateInteractor

    @Binding private var isShowing: Bool

    @State private var activeSheet: ActiveSheet?
    @State private var centerCoordinate = CLLocationCoordinate2D()

    init(isShowing: Binding<Bool>) {
        _isShowing = isShowing
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Stations") {
                    if appState.tides.isEmpty {
                        Text("No stations yet")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(appState.tides, id: \.stationName) { (tide: SDTide) in
                            FavoriteRow(tide: tide, isShowingFavorites: $isShowing)
                        }
                        .onDelete(perform: deleteStations)
                    }
                }

                Section("Siri") {
                    ForEach(SiriShortcutDefinition.all, id: \.title) { definition in
                        SiriShortcutRow(definition: definition)
                    }
                }

                Section("Add Station") {
                    Button {
                        activeSheet = .map
                    } label: {
                        AddStationLabel(title: "From Map", systemImage: "map")
                    }

                    Button {
                        activeSheet = .list
                    } label: {
                        AddStationLabel(title: "Browse Regions", systemImage: "globe")
                    }
                }
            }
            .navigationTitle("Favorites")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        isShowing = false
                    }
                }
            }
            .sheet(item: $activeSheet) { item in
                switch item {
                case .map:
                    MapSelectionView(centerCoordinate: $centerCoordinate, activeSheet: $activeSheet)
                        .environmentObject(appState)
                        .environmentObject(config)
                case .list:
                    RegionSelectionView(activeSheet: $activeSheet)
                        .environmentObject(appState)
                        .environmentObject(config)
                }
            }
        }
    }

    private func deleteStations(at offsets: IndexSet) {
        let names = offsets.compactMap { index in
            appState.tides.indices.contains(index) ? appState.tides[index].stationName : nil
        }

        for name in names {
            if config.settings.legacyMode {
                interactor.removeFavoriteLegacyLocation(name: name)
            } else {
                interactor.removeFavoriteStandardLocation(name: name)
            }
        }

        interactor.updateState(appState: appState, settings: config.settings)
    }
}

private struct AddStationLabel: View {
    let title: String
    let systemImage: String

    var body: some View {
        HStack {
            Label(title, systemImage: systemImage)
                .foregroundStyle(.primary)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
    }
}

enum ActiveSheet: Identifiable {
    case map, list

    var id: Int {
        hashValue
    }
}
