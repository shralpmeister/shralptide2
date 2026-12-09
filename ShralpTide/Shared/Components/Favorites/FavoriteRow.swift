//
//  FavoriteRow.swift
//  SwiftTides
//
//  Created by Michael Parlee on 1/11/21.
//

import ShralpTideFramework
import SwiftUI

struct FavoriteRow: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var config: ConfigHelper
    @Environment(\.appStateInteractor) private var interactor: AppStateInteractor

    @Binding private var isShowingFavorites: Bool

    private var tide: SDTide

    init(tide: SDTide, isShowingFavorites: Binding<Bool>) {
        self.tide = tide
        _isShowingFavorites = isShowingFavorites
    }

    private var isSelected: Bool {
        guard appState.tides.indices.contains(appState.locationPage) else { return false }
        return appState.tides[appState.locationPage].stationName == tide.stationName
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(tide.shortLocationName)
                    .font(.body)

                Text(tide.currentTideString)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)

            Spacer(minLength: 8)

            if isSelected {
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.tint)
                    .accessibilityLabel("Selected station")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture {
            if config.settings.legacyMode {
                interactor.setSelectedLegacyLocation(name: tide.stationName)
            } else {
                interactor.setSelectedStandardLocation(name: tide.stationName)
            }
            interactor.updateState(appState: appState, settings: config.settings)
            isShowingFavorites = false
        }
    }
}
