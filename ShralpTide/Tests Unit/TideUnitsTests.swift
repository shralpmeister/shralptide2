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
