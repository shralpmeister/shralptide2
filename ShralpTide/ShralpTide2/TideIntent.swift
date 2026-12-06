//
//  TideIntent.swift
//  ShralpTide
//
//  Lets Siri and the Shortcuts app report the tide for the station selected
//  in the app. The intent regenerates a short tide window on demand, then
//  refreshes the lock screen snapshot.
//

import AppIntents
import Foundation
import ShralpTideFramework
import SwiftUI
import WidgetKit

struct TideIntent: AppIntent {
    static var title: LocalizedStringResource = "Tide Report"
    static var description = IntentDescription(
        "Get the current tide and the next high or low tide."
    )
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView & ReturnsValue<TideReportEntity> {
        let report = TideIntentRunner.report()
        return .result(
            value: TideReportEntity(report: report),
            dialog: "\(report.text)",
            view: TideSnippetView(report: report)
        )
    }
}

struct ShralpTideShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: TideIntent(),
            phrases: [
                "What's the tide in \(.applicationName)",
                "Tide report in \(.applicationName)",
                "How's the tide in \(.applicationName)"
            ],
            shortTitle: "Tide Report",
            systemImageName: "water.waves"
        )
    }
}

private enum TideIntentRunner {
    private static let suiteName = "group.com.shralpsoftware.shared.config"

    static func report() -> TideReport {
        let snapshot = TideGlanceSnapshot.load()
        let station = snapshot?.stationName ?? TideReportProvider.defaultStation
        let units = snapshot?.unitsPref ?? preferredUnits()

        let report = TideReportProvider.report(station: station, units: units)
        if let tide = report.tide {
            TideGlanceSnapshot.save(
                TideGlanceSnapshot.build(
                    tide: tide,
                    stationName: station,
                    units: units
                )
            )
            WidgetCenter.shared.reloadTimelines(ofKind: TideGlanceSnapshot.widgetKind)
        }
        return report
    }

    private static func preferredUnits() -> SDTideUnitsPref {
        let pref = UserDefaults(suiteName: suiteName)?.string(forKey: "units_preference")
        return pref == "metric" ? .METRIC : .US
    }
}
