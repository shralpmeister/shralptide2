//
//  TideUnitsTests.swift
//  TideUnitsTests
//
//  Regression tests for the feet/metres boundary between SDTideFactory and
//  the Swift display helpers.
//

import XCTest
import ShralpTideFramework

final class TideFormattingTests: XCTestCase {
    func testUSFormattingKeepsRawFeet() {
        XCTAssertEqual(String.tideFormatString(value: 1.5516, units: .US), "1.55ft")
        XCTAssertEqual(String.tideFormatStringSmall(value: 1.5516, units: .US), "1.6ft")
    }

    func testSmallFormattingRoundsHalvesUp() {
        XCTAssertEqual(String.tideFormatStringSmall(value: 1.15, units: .US), "1.2ft")
        XCTAssertEqual(String.tideFormatStringSmall(value: 5.85, units: .US), "5.9ft")
        XCTAssertEqual(String.tideFormatStringSmall(value: 0.25, units: .US), "0.3ft")
        XCTAssertEqual(String.tideFormatStringSmall(value: 2.0, units: .US), "2.0ft")
    }

    func testMetricFormattingKeepsRawMetres() {
        XCTAssertEqual(String.tideFormatString(value: 0.4729, units: .METRIC), "0.47m")
        XCTAssertEqual(String.tideFormatStringSmall(value: 0.4729, units: .METRIC), "0.5m")
    }

    func testMetricFormattingDoesNotConvertFeetAgain() {
        let feet: Float = 1.5516039
        let metres = feet * 0.3048

        XCTAssertEqual(String.tideFormatString(value: feet, units: .US), "1.55ft")
        XCTAssertEqual(String.tideFormatString(value: metres, units: .METRIC), "0.47m")
        XCTAssertNotEqual(String.tideFormatString(value: metres, units: .METRIC), "0.14m")
    }
}

final class TideUsageProfileTests: XCTestCase {
    func testNoBoostWithoutEnoughSignal() {
        var profile = TideUsageProfile()
        profile.openHours[6] = 2
        XCTAssertEqual(profile.boost(forHour: 6), 0)
    }

    func testTopAndSecondPlanningHoursGetABoost() {
        var profile = TideUsageProfile()
        profile.openHours[6] = 4
        profile.openHours[8] = 3

        XCTAssertEqual(profile.boost(forHour: 6), 2)
        XCTAssertEqual(profile.boost(forHour: 8), 1)
        XCTAssertEqual(profile.boost(forHour: 7), 0)
    }

    func testWidgetTapsOutweighAppOpens() {
        var profile = TideUsageProfile()
        profile.openHours[6] = 3
        profile.tapHours[18] = 2

        XCTAssertEqual(profile.boost(forHour: 18), 2)
        XCTAssertEqual(profile.boost(forHour: 6), 1)
    }

    func testPlanningIntervalsCoverTheTopHour() throws {
        var profile = TideUsageProfile()
        profile.openHours[6] = 4

        let date = try XCTUnwrap(
            Calendar.current.date(from: DateComponents(year: 2026, month: 6, day: 1, hour: 5))
        )
        let intervals = profile.planningIntervals(from: date, days: 1)

        XCTAssertEqual(intervals.count, 1)
        XCTAssertEqual(Calendar.current.component(.hour, from: intervals[0].start), 5)
        XCTAssertEqual(Calendar.current.component(.hour, from: intervals[0].end), 6)
    }
}

final class TideGlanceSnapshotTests: XCTestCase {
    private let station = "La Jolla (Scripps Institution Wharf), California"

    override class func setUp() {
        super.setUp()
        let bundle = Bundle(for: SDTideFactory.self)
        let harmonics = [
            "harmonics-20040614-wxtide",
            "harmonics-dwf-20081228-free",
            "harmonics-dwf-20081228-nonfree",
        ]
        .compactMap { bundle.path(forResource: $0, ofType: "tcd") }
        .joined(separator: ":")
        setenv("HFILE_PATH", harmonics, 1)
    }

    private func makeSnapshot(
        units: SDTideUnitsPref = .US,
        now: Date = Date()
    ) throws -> TideGlanceSnapshot {
        let start = Calendar.current.startOfDay(for: now)
        let tides = SDTideFactory.tides(
            forStationName: station,
            withInterval: 900,
            forDays: 1,
            withUnits: units,
            from: start
        )
        let tide = try XCTUnwrap(SDTide(byCombiningTides: tides))
        return TideGlanceSnapshot.build(
            tide: tide,
            stationName: station,
            units: units,
            now: now
        )
    }

    func testSnapshotContainsCurrentAndFutureEntries() throws {
        let now = Date()
        let snapshot = try makeSnapshot()

        XCTAssertEqual(snapshot.version, TideGlanceSnapshot.schemaVersion)
        XCTAssertEqual(snapshot.units, "US")
        XCTAssertFalse(snapshot.entries.isEmpty)
        XCTAssertTrue(snapshot.entries.allSatisfy { (0...1).contains($0.tideFraction) })
        XCTAssertTrue(snapshot.entries.dropFirst().allSatisfy { $0.date > now })
    }

    func testTideFractionUsesCurrentCycleLowAndHigh() throws {
        let calendar = Calendar.current
        let noon = try XCTUnwrap(
            calendar.date(bySettingHour: 12, minute: 0, second: 0, of: Date())
        )
        let snapshot = try makeSnapshot(now: noon)
        let datum = try XCTUnwrap(snapshot.entries.first)

        let low = try XCTUnwrap(datum.lowEvent)
        let high = try XCTUnwrap(datum.highEvent)

        XCTAssertEqual(low.type, "low")
        XCTAssertEqual(high.type, "high")

        if datum.rising {
            XCTAssertLessThan(low.time, noon)
            XCTAssertGreaterThan(high.time, noon)
        } else {
            XCTAssertGreaterThan(low.time, noon)
            XCTAssertLessThan(high.time, noon)
        }

        XCTAssertLessThanOrEqual(low.height, datum.height + 0.01)
        XCTAssertGreaterThanOrEqual(high.height, datum.height - 0.01)

        let span = high.height - low.height
        XCTAssertGreaterThan(span, 0.0001)

        let expected = min(
            max(Double((datum.height - low.height) / span), 0),
            1
        )
        XCTAssertEqual(datum.tideFraction, expected, accuracy: 0.0001)
    }

    func testSnapshotRoundTripsThroughStorage() throws {
        let snapshot = try makeSnapshot(units: .METRIC)
        let suiteName = "TideGlanceSnapshotTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        TideGlanceSnapshot.save(snapshot, to: defaults)
        let loaded = try XCTUnwrap(TideGlanceSnapshot.load(from: defaults))

        XCTAssertEqual(loaded.units, "metric")
        XCTAssertEqual(loaded.stationName, snapshot.stationName)
        XCTAssertEqual(loaded.entries.count, snapshot.entries.count)
    }
}

final class TideReportProviderTests: XCTestCase {
    private let station = "La Jolla (Scripps Institution Wharf), California"

    private func noon() throws -> Date {
        try XCTUnwrap(
            Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: Date())
        )
    }

    func testNextHighAndLowAreFutureTideEvents() throws {
        let now = try noon()

        let high = TideReportProvider.nextEventReport(
            kind: .high, station: station, units: .US, now: now
        )
        let low = TideReportProvider.nextEventReport(
            kind: .low, station: station, units: .US, now: now
        )

        let highEvent = try XCTUnwrap(high.event)
        let lowEvent = try XCTUnwrap(low.event)

        XCTAssertGreaterThan(highEvent.time, now)
        XCTAssertGreaterThan(lowEvent.time, now)
        XCTAssertEqual(highEvent.type, "high")
        XCTAssertEqual(lowEvent.type, "low")
        XCTAssertTrue(high.text.contains("next high tide"))
        XCTAssertTrue(low.text.contains("next low tide"))
    }

    func testReportIncludesChartAndDisplayValues() throws {
        let now = try noon()
        let report = TideReportProvider.report(station: station, units: .US, now: now)

        let chart = try XCTUnwrap(report.chart)
        XCTAssertGreaterThan(chart.points.count, 2)
        XCTAssertTrue((0...1).contains(chart.nowX))
        XCTAssertTrue((0...1).contains(chart.nowY))
        XCTAssertFalse(chart.startText.isEmpty)
        XCTAssertFalse(chart.endText.isEmpty)

        XCTAssertTrue(report.heightText.hasSuffix("ft"))
        XCTAssertFalse(report.remainingText.isEmpty)
        XCTAssertNotNil(report.nextEvent)
        XCTAssertTrue(["high", "low"].contains(report.nextEvent?.type ?? ""))
    }

    func testNextTideIsHighOrLow() throws {
        let now = try noon()
        let report = TideReportProvider.nextEventReport(
            kind: .next, station: station, units: .US, now: now
        )

        let event = try XCTUnwrap(report.event)
        XCTAssertTrue(["high", "low"].contains(event.type))
        XCTAssertGreaterThan(event.time, now)
        XCTAssertTrue(report.text.contains("next tide"))
    }

    func testReportForFutureDayAndTimeUsesFutureWording() throws {
        let now = try noon()
        let tomorrow = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: 1, to: now))
        let at3 = try XCTUnwrap(
            Calendar.current.date(bySettingHour: 15, minute: 0, second: 0, of: tomorrow)
        )

        let report = TideReportProvider.report(station: station, units: .US, at: at3)

        XCTAssertFalse(report.unavailable)
        XCTAssertTrue(report.text.contains("will be"), report.text)
        XCTAssertTrue(report.text.contains("tomorrow at"), report.text)
        XCTAssertTrue(report.text.contains("After that"), report.text)
    }

    func testDayReportListsTheDaysEvents() throws {
        let now = try noon()
        let tomorrow = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: 1, to: now))

        let summary = TideReportProvider.dayReport(
            station: station, units: .US, date: tomorrow
        )

        XCTAssertTrue(summary.hasPrefix("Tides at La Jolla tomorrow:"), summary)
        XCTAssertTrue(summary.contains("high"), summary)
        XCTAssertTrue(summary.contains("low"), summary)
    }
}

final class TideFactoryUnitsTests: XCTestCase {
    private let station = "La Jolla (Scripps Institution Wharf), California"

    override class func setUp() {
        super.setUp()

        let bundle = Bundle(for: SDTideFactory.self)
        let harmonics = [
            "harmonics-20040614-wxtide",
            "harmonics-dwf-20081228-free",
            "harmonics-dwf-20081228-nonfree",
        ]
        .compactMap { bundle.path(forResource: $0, ofType: "tcd") }
        .joined(separator: ":")
        setenv("HFILE_PATH", harmonics, 1)
    }

    private func tide(units: SDTideUnitsPref, on date: Date = Date()) throws -> SDTide {
        let tides = SDTideFactory.tides(
            forStationName: station,
            withInterval: 900,
            forDays: 1,
            withUnits: units,
            from: Calendar.current.startOfDay(for: date)
        )
        return try XCTUnwrap(SDTide(byCombiningTides: tides))
    }

    func testFactoryEmitsTheRequestedUnits() throws {
        let date = try XCTUnwrap(
            Calendar.current.date(from: DateComponents(year: 2026, month: 6, day: 1, hour: 12))
        )
        let usTide = try tide(units: .US, on: date)
        let metricTide = try tide(units: .METRIC, on: date)

        XCTAssertEqual(usTide.unitShort, "ft")
        XCTAssertEqual(metricTide.unitShort, "m")

        let feet = try XCTUnwrap(usTide.allIntervals.first).height
        let metres = try XCTUnwrap(metricTide.allIntervals.first).height
        XCTAssertEqual(metres, feet * 0.3048, accuracy: 0.0001)
    }

    func testDisplayHelpersAgreeWithFactoryUnits() throws {
        let usTide = try tide(units: .US)
        let metricTide = try tide(units: .METRIC)

        let usHeight = try XCTUnwrap(usTide.allIntervals.first).height
        let metricHeight = try XCTUnwrap(metricTide.allIntervals.first).height

        XCTAssertTrue(String.tideFormatString(value: usHeight, units: .US).hasSuffix("ft"))
        XCTAssertTrue(String.tideFormatString(value: metricHeight, units: .METRIC).hasSuffix("m"))
        XCTAssertTrue(usTide.currentTideString.hasSuffix("ft▲") || usTide.currentTideString.hasSuffix("ft▼"))
        XCTAssertTrue(
            metricTide.currentTideString.hasSuffix("m▲")
                || metricTide.currentTideString.hasSuffix("m▼")
        )
    }
}
