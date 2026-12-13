//
//  PadContentView.swift
//  SwiftTides
//
//  Created by Michael Parlee on 3/21/21.
//

import SwiftUI

struct PadContentView: View {
    @Environment(\.horizontalSizeClass) var horizontalSizeClass

    @EnvironmentObject var appState: AppState
    @EnvironmentObject var config: ConfigHelper
    
    @State private var isPopoverShowing = false
    @State private var showingFavorites = false

    @State private var isFirstLaunch = true
    @State private var pageIndex: Int = 0
    @State private var selectedTideDay: SingleDayTideModel? = nil

    var body: some View {
        VStack {
            ZStack(alignment: .trailing) {
                Button(action: {
                    isPopoverShowing = true
                }) {
                    Text("Location")
                        .padding()
                }
                .popover(isPresented: $isPopoverShowing) {
                    FavoritesListView(isShowing: $isPopoverShowing)
                        .environmentObject(self.appState)
                        .environmentObject(self.config)
                        .frame(
                            minWidth: 340,
                            idealWidth: 380,
                            minHeight: 480,
                            idealHeight: 600
                        )
                }
                Text(
                    appState.tides.count > 0 ? appState.tides[appState.locationPage].shortLocationName : ""
                )
                .font(.title3)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.trailing, 100)
                .padding(.leading, 100)
                .frame(maxWidth: .infinity)
            }
            .frame(maxHeight: 20)
            PadTidesView(pageIndex: $pageIndex, selectedTideDay: $selectedTideDay)
        }
        .onAppear {
            isFirstLaunch = false

            #if DEBUG
            // Lets a debug launch show the popover for layout checks:
            // simctl launch ... -showLocationPopover
            if ProcessInfo.processInfo.arguments.contains("-showLocationPopover") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                    isPopoverShowing = true
                }
            }
            #endif
        }
        .preferredColorScheme(.dark)
    }
}
