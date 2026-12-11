//
//  SwiftTidesApp.swift
//  Shared
//
//  Created by Michael Parlee on 7/12/20.
//

import Foundation
import SwiftUI
import WidgetKit

@main
struct ShralpTideApp: App {
    @Environment(\.appStateInteractor) private var appStateInteractor: AppStateInteractor
    @Environment(\.scenePhase) private var scenePhase

    @StateObject private var appState = AppState()

    @State private var isFirstLaunch = true
    @State private var showingWhatsNew = false
    @State private var showingStationPicker = false
    @AppStorage("whatsNewSeenID") private var whatsNewSeenID = ""
    @AppStorage("hasLaunchedBefore") private var hasLaunchedBefore = false
    @AppStorage("hasCompletedInitialStationSelection")
    private var hasCompletedInitialStationSelection = false

    @Environment(\.watchSessionManager) var watchSessionMgr: WatchSessionManager

    private let hadExistingStore: Bool

    init() {
        hadExistingStore = Self.existingStoreExists()
        TideGlanceRefresh.register()
    }

    private var idiom: UIUserInterfaceIdiom { UIDevice.current.userInterfaceIdiom }

    var body: some Scene {
        WindowGroup {
            contentView()
                .preferredColorScheme(.dark)
                .environmentObject(appState.config)
                .environmentObject(appState)
                .onReceive(appState.config.$settings) { newValue in
                    appStateInteractor.updateState(appState: appState, settings: newValue)
                    watchSessionMgr.sendStateUpdate()
                }
                .onOpenURL { self.setLocation($0) }
                .onReceive(
                    NotificationCenter.default.publisher(
                        for: UIApplication.willEnterForegroundNotification
                    )
                ) { _ in
                    TideUsageProfile.recordAppOpen()
                    watchSessionMgr.sendUsageProfile()

                    // Settings live in the shared defaults and may have changed
                    // in the Settings app while this process was suspended.
                    appState.config.reload()

                    let startDate = self.appState.tides[appState.locationPage].startTime!
                    if Calendar.current.isDateInYesterday(startDate) {
                        appStateInteractor.updateState(appState: appState, settings: appState.config.settings)
                    }
                }
                .onChange(of: scenePhase) { _, phase in
                    guard phase == .background else { return }
                    TideGlanceRefresh.regenerateSnapshot()
                    TideGlanceRefresh.schedule()
                }
                .onAppear {
                    TideUsageProfile.recordAppOpen()
                    self.watchSessionMgr.appState = appState
                    self.watchSessionMgr.startSession()
                    self.watchSessionMgr.sendUsageProfile()
                    TideGlanceRefresh.schedule()

                    #if DEBUG
                    // Lets a debug launch rehearse the upgrade path:
                    // devicectl ... -- -resetWhatsNew
                    if ProcessInfo.processInfo.arguments.contains("-resetWhatsNew") {
                        whatsNewSeenID = ""
                    }
                    #endif

                    if !hasLaunchedBefore {
                        hasLaunchedBefore = true

                        if hadExistingStore {
                            hasCompletedInitialStationSelection = true
                            if whatsNewSeenID != WhatsNew.currentID {
                                showingWhatsNew = true
                            }
                        } else {
                            // New install: the station picker is the first-run
                            // experience, so skip the What's New sheet.
                            whatsNewSeenID = WhatsNew.currentID
                            showingStationPicker = true
                        }
                    } else if !hasCompletedInitialStationSelection {
                        showingStationPicker = true
                    } else if whatsNewSeenID != WhatsNew.currentID {
                        showingWhatsNew = true
                    }
                }
                .sheet(
                    isPresented: $showingWhatsNew,
                    onDismiss: { whatsNewSeenID = WhatsNew.currentID }
                ) {
                    WhatsNewView()
                }
                .fullScreenCover(isPresented: $showingStationPicker) {
                    FirstRunStationPicker {
                        hasCompletedInitialStationSelection = true
                        showingStationPicker = false
                    }
                    .environmentObject(appState)
                    .environmentObject(appState.config)
                }
        }
    }

    private static func existingStoreExists() -> Bool {
        guard let directory = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: TideGlanceSnapshot.suiteName
        ) else {
            return false
        }
        return FileManager.default.fileExists(
            atPath: directory.appendingPathComponent("datastore.sqlite").path
        )
    }

    private func contentView() -> some View {
        if idiom == .phone {
            return AnyView(PhoneContentView())
        } else {
            return AnyView(PadContentView())
        }
    }
    
    private func setLocation(_ url: URL) {
        if url.scheme != "shralp" {
            return
        }
        let parts = url.absoluteString.split { char in char == ":" || char == "?" }
        if parts[1] != "location" {
            return
        }
        TideUsageProfile.recordWidgetTap()
        watchSessionMgr.sendUsageProfile()
        let query = parts.last?.components(separatedBy: "=") ?? ["empty"]
        if query.count == 2 && query[0] == "name" && query[1] != "empty" {
            let locationName = query[1].removingPercentEncoding!
            let locations = appStateInteractor.favoriteLocations(legacyMode: appState.config.settings.legacyMode)
            let locationNames = locations.map { $0.locationName }
            let selectedIndex = locationNames.firstIndex(of: locationName)
            if appState.locationPage != selectedIndex {
                if appState.config.settings.legacyMode {
                    appStateInteractor.setSelectedLegacyLocation(name: locationName)
                } else {
                    appStateInteractor.setSelectedStandardLocation(name: locationName)
                }
                appStateInteractor.updateState(appState: appState, settings: appState.config.settings)
            }
        }
    }
}
