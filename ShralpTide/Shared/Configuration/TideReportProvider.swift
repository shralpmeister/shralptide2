//
//  TideReportProvider.swift
//  ShralpTide
//
//  Shared tide report used by the App Intent (Siri/Shortcuts) and the
//  SiriKit intent handled in LocationIntentsExtension.
//

import Foundation
import ShralpTideFramework

struct TideReport {
    let tide: SDTide?
    let station: String
    let height: Float
    let rising: Bool
    let units: SDTideUnitsPref
    let nextEvent: TideReportEvent?
    let unavailable: Bool

    var text: String {
        guard !unavailable else {
            return "I couldn't get the tide for \(station) right now."
        }

        let direction = rising ? "rising" : "falling"
        let reading = "\(rounded(height)) \(unitWord)"

        guard let nextEvent else {
            return "The tide at \(station) is \(reading) and \(direction)."
        }

        let time = DateFormatter.localizedString(
            from: nextEvent.time,
            dateStyle: .none,
            timeStyle: .short
        )
        return "The tide at \(station) is \(reading) and \(direction). "
            + "The next \(nextEvent.type) tide is \(rounded(nextEvent.height)) "
            + "\(unitWord) at \(time)."
    }

    private var unitWord: String {
        units == .METRIC ? "meters" : "feet"
    }

    private func rounded(_ value: Float) -> String {
        String.tideRoundedValue(value: value)
    }
}

struct TideReportEvent {
    let height: Float
    let type: String
    let time: Date
}

enum TideEventKind {
    case next
    case high
    case low
}

struct TideEventReport {
    let station: String
    let kind: TideEventKind
    let units: SDTideUnitsPref
    let event: TideReportEvent?
    let unavailable: Bool

    var text: String {
        guard !unavailable, let event else {
            return "I couldn't find the next tide for \(station) right now."
        }

        let reading = "\(String.tideRoundedValue(value: event.height)) \(unitWord)"
        let time = formattedTime(event.time)

        switch kind {
        case .high:
            return "The next high tide at \(station) is \(reading) \(time)."
        case .low:
            return "The next low tide at \(station) is \(reading) \(time)."
        case .next:
            return "The next tide at \(station) is a \(event.type) tide, \(reading) \(time)."
        }
    }

    private var unitWord: String {
        units == .METRIC ? "meters" : "feet"
    }

    private func formattedTime(_ date: Date) -> String {
        let time = DateFormatter.localizedString(
            from: date,
            dateStyle: .none,
            timeStyle: .short
        )

        if Calendar.current.isDateInToday(date) {
            let interval = date.timeIntervalSinceNow
            if interval > 0, interval < 6 * 60 * 60 {
                let formatter = RelativeDateTimeFormatter()
                formatter.unitsStyle = .full
                let relative = formatter.localizedString(for: date, relativeTo: Date())
                return "\(relative), at \(time)"
            }
            return "at \(time)"
        }

        if Calendar.current.isDateInTomorrow(date) {
            return "tomorrow at \(time)"
        }

        let day = DateFormatter.localizedString(
            from: date,
            dateStyle: .full,
            timeStyle: .none
        )
        return "on \(day) at \(time)"
    }
}

enum TideReportProvider {
    static let defaultStation = "La Jolla (Scripps Institution Wharf), California"

    static func report(
        station: String,
        units: SDTideUnitsPref,
        now: Date = Date()
    ) -> TideReport {
        guard let tide = tide(station: station, units: units, now: now) else {
            return TideReport(
                tide: nil,
                station: shortName(station),
                height: 0,
                rising: true,
                units: units,
                nextEvent: nil,
                unavailable: true
            )
        }

        let minutes = now.timeInMinutesSinceMidnight()
        let height = tide.find(forTime: minutes)
        let rising = tide.tideDirection(forTime: minutes) == .rising
        let next = nextEvent(in: tide, kind: .next, after: now)

        return TideReport(
            tide: tide,
            station: shortName(tide.shortLocationName ?? station),
            height: height,
            rising: rising,
            units: units,
            nextEvent: next,
            unavailable: false
        )
    }

    static func nextEventReport(
        kind: TideEventKind,
        station: String,
        units: SDTideUnitsPref,
        now: Date = Date()
    ) -> TideEventReport {
        guard let tide = tide(station: station, units: units, now: now) else {
            return TideEventReport(
                station: shortName(station),
                kind: kind,
                units: units,
                event: nil,
                unavailable: true
            )
        }

        let event = nextEvent(in: tide, kind: kind, after: now)
        return TideEventReport(
            station: shortName(tide.shortLocationName ?? station),
            kind: kind,
            units: units,
            event: event,
            unavailable: event == nil
        )
    }

    private static func nextEvent(
        in tide: SDTide,
        kind: TideEventKind,
        after date: Date
    ) -> TideReportEvent? {
        tide.events.compactMap { event -> TideReportEvent? in
            guard let time = event.eventTime, time > date else { return nil }

            switch kind {
            case .high:
                guard event.eventType == .max else { return nil }
            case .low:
                guard event.eventType == .min else { return nil }
            case .next:
                guard event.eventType == .max || event.eventType == .min else { return nil }
            }

            return TideReportEvent(
                height: event.eventHeight,
                type: event.eventTypeDescription.lowercased(),
                time: time
            )
        }
        .min { $0.time < $1.time }
    }

    static func tide(
        station: String,
        units: SDTideUnitsPref,
        now: Date = Date()
    ) -> SDTide? {
        let tides = SDTideFactory.tides(
            forStationName: station,
            withInterval: 900,
            forDays: 2,
            withUnits: units,
            from: now.startOfDay()
        )
        return SDTide(byCombiningTides: tides)
    }

    static func shortName(_ name: String) -> String {
        name.components(separatedBy: " (").first ?? name
    }
}
