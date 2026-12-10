//
//  TideGlanceRefresh.swift
//  ShralpTide
//
//  Keeps the Lock Screen snapshot fresh when the app isn't opened: once when
//  the app goes to the background, and again from a background refresh task.
//

#if os(iOS)

import BackgroundTasks
import Foundation
import ShralpTideFramework
import WidgetKit

enum TideGlanceRefresh {
    static let taskIdentifier = "com.shralpsoftware.ShralpTide2.refreshTideGlance"

    /// Must be called before the app finishes launching.
    static func register() {
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: taskIdentifier,
            using: nil
        ) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            handle(refreshTask)
        }
    }

    /// Ask the system for another refresh. iOS decides when (or whether) to
    /// run it, so this is a best-effort top-up between app launches.
    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 6 * 60 * 60)

        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            // The simulator and some devices refuse background scheduling.
            // Refreshing when the app backgrounds still covers normal use.
        }
    }

    private static func handle(_ task: BGAppRefreshTask) {
        schedule()
        task.expirationHandler = {}

        let success = regenerateSnapshot()
        task.setTaskCompleted(success: success)
    }

    /// Rebuild the compact snapshot the Lock Screen widget reads. The widget
    /// only slices this snapshot, so the tide engine still never runs in the
    /// widget extension.
    @discardableResult
    static func regenerateSnapshot() -> Bool {
        guard let snapshot = TideGlanceSnapshot.load() else { return false }

        let units = snapshot.unitsPref
        let tides = SDTideFactory.tides(
            forStationName: snapshot.stationName,
            withInterval: 900,
            forDays: 2,
            withUnits: units,
            from: Date().startOfDay()
        )
        guard let tide = SDTide(byCombiningTides: tides) else { return false }

        TideGlanceSnapshot.save(
            TideGlanceSnapshot.build(
                tide: tide,
                stationName: snapshot.stationName,
                units: units
            )
        )
        WidgetCenter.shared.reloadTimelines(ofKind: TideGlanceSnapshot.widgetKind)
        return true
    }
}

#endif
