//
//  WatchSessionManager.swift
//  ShralpTide2
//
//  Created by Michael Parlee on 10/18/16.
//
//

import Foundation
import WatchConnectivity
import WatchKit

@objc class WatchSessionManager: NSObject, WCSessionDelegate {
    @objc public static let sharedInstance = WatchSessionManager()
    override private init() {
        super.init()
    }

    @objc public let session = WCSession.default

    @objc func startSession() {
        session.delegate = self
        session.activate()
    }

    /// Ask the phone for settings, then make sure we have tides to show.
    private func provisionAndRefresh() {
        DispatchQueue.main.async {
            let delegate = ExtensionDelegate.shared
            delegate.provisionUserDefaults()
            delegate.checkAndRefreshTides()
            delegate.refreshComplications()
        }
    }

    /** Called when the session has completed activation. If session state is WCSessionActivationStateNotActivated there will be an error with more details. */
    func session(_: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        if let error {
            print("Activation failed with error: \(error)")
            return
        }
        guard activationState == .activated else { return }
        print("WatchConnectivity session active!")
        if session.isReachable {
            provisionAndRefresh()
        }
    }

    /// Reachability commonly turns on *after* the app becomes active, so rely on
    /// this rather than only provisioning from applicationDidBecomeActive.
    func sessionReachabilityDidChange(_ session: WCSession) {
        NSLog("WatchConnectivity reachability changed: \(session.isReachable)")
        if session.isReachable {
            provisionAndRefresh()
        }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        guard message["message_type"] as? String == "settings_update" else { return }
        ConfigHelper.sharedInstance.provision(message: message)
        NSLog("Processed settings update from iPhone")
        DispatchQueue.main.async {
            let delegate = ExtensionDelegate.shared
            delegate.checkAndRefreshTides()
            delegate.refreshComplications()
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        var needsRefresh = false

        if applicationContext["message_type"] as? String == "settings_update" {
            ConfigHelper.sharedInstance.provision(message: applicationContext)
            NSLog("Processed settings update from iPhone context")
            needsRefresh = true
        }

        if let data = applicationContext["usage_profile"] as? Data {
            TideUsageProfile.merge(from: data)
            NSLog("Merged usage profile from iPhone")
            needsRefresh = true
        }

        guard needsRefresh else { return }
        DispatchQueue.main.async {
            let delegate = ExtensionDelegate.shared
            delegate.checkAndRefreshTides()
            delegate.refreshComplications()
        }
    }
}
