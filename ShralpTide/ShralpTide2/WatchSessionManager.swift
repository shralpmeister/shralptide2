//
//  WatchSessionManager.swift
//  ShralpTide2
//
//  Created by Michael Parlee on 10/18/16.
//
//

import Foundation
import WatchConnectivity
import OSLog

class WatchSessionManager: NSObject, WCSessionDelegate {
    private let log = Logger(subsystem: "WatchSessionManager", category: "main")
    
    private let session: WCSession? = WCSession.isSupported() ? WCSession.default : nil

    private var validSession: WCSession? {
        // paired - the user has to have their device paired to the watch
        // watchAppInstalled - the user must have your watch app installed

        // Note: if the device is paired, but your watch app is not installed
        // consider prompting the user to install it for a better experience

        if let session = session, session.isPaired, session.isWatchAppInstalled {
            return session
        }
        return nil
    }

    var appState: AppState?

    func startSession() {
        session?.delegate = self
        session?.activate()
    }

    /** Called when the session has completed activation. If session state is WCSessionActivationStateNotActivated there will be an error with more details. */
    func session(_: WCSession, activationDidCompleteWith _: WCSessionActivationState, error: Error?) {
        if error != nil {
            log.error("Activation failed with error: \(String(describing: error))")
        } else {
            log.info("WatchConnectivity session active!")
            sendUsageProfile()
        }
    }

    /// Send the phone's passive usage profile to the watch. Application
    /// context is used so it survives the watch being unreachable at launch.
    func sendUsageProfile() {
        updateWatchContext()
    }

    func session(_: WCSession, didReceiveMessage message: [String: Any],
                        replyHandler: @escaping ([String: Any]) -> Void)
    {
        if let request = message["request"] as! String? {
            if request == "provision" {
                if let settings = settingsPayload() {
                    replyHandler(settings)
                }
            }
        }
    }
    
    func sendStateUpdate() {
        updateWatchContext()

        guard session?.isReachable ?? false,
              var settings = settingsPayload() else { return }
        settings["message_type"] = "settings_update"

        session?.sendMessage(settings, replyHandler: nil, errorHandler: { _ in
            self.log.info("Unable to send settings update to watch")
        })
    }

    /// Application context is queued when the watch is unreachable and applied
    /// in the background, so units and the station reach the watch without
    /// opening the watch app.
    private func updateWatchContext() {
        guard let session else { return }

        var context: [String: Any] = [:]
        if let data = TideUsageProfile.load().encodedData {
            context["usage_profile"] = data
        }
        if let settings = settingsPayload() {
            context.merge(settings) { _, new in new }
            context["message_type"] = "settings_update"
        }
        guard !context.isEmpty else { return }

        do {
            try session.updateApplicationContext(context)
        } catch {
            log.info("Unable to update watch context: \(error.localizedDescription)")
        }
    }

    /// The watch needs plain preference values, not the Settings bundle's
    /// specification dictionary.
    private func settingsPayload() -> [String: Any]? {
        guard let state = appState,
              state.tides.indices.contains(state.locationPage) else { return nil }

        var settings: [String: Any] = [
            "units_preference": state.config.settings.unitsPref,
            "days_preference": state.config.settings.daysPref,
            "currents_preference": state.config.settings.showsCurrentsPref,
            "legacy_data": state.config.settings.legacyMode,
            "selected_station": state.tides[state.locationPage].stationName,
            "favorite_locations": state.tides.map { $0.stationName },
        ]

        if let data = TideUsageProfile.load().encodedData {
            settings["usage_profile"] = data
        }
        return settings
    }

    /** Called when the session can no longer be used to modify or add any new transfers and, all interactive messages will be cancelled, but delegate callbacks for background transfers can still occur. This will happen when the selected watch is being changed. */
    func sessionDidBecomeInactive(_: WCSession) {
        log.info("Session became inactive")
    }

    /** Called when all delegate callbacks for the previously selected watch has occurred. The session can be re-activated for the now selected watch using activateSession. */
    func sessionDidDeactivate(_: WCSession) {
        log.info("Session deactivated")
    }
}
