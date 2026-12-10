//
//  TideReportProvider.swift
//  ShralpTide
//
//  Shared tide report used by the App Intent (Siri/Shortcuts) and the
//  SiriKit intent handled in LocationIntentsExtension.
//

import Foundation
import ShralpTideFramework

struct TideChartPoint {
    /// 0 at the start of the current cycle, 1 at the next event.
    let x: Double
    /// 0 at the low of the cycle, 1 at the high.
    let y: Double
}

struct TideChartData {
    let points: [TideChartPoint]
    let nowX: Double
    let nowY: Double
    let startText: String
    let endText: String
}

struct TideReport {
    let tide: SDTide?
    let date: Date
    let station: String
    let height: Float
    let rising: Bool
    let units: SDTideUnitsPref
    let nextEvent: TideReportEvent?
    let chart: TideChartData?
    let unavailable: Bool

    var valueText: String {
        rounded(height)
    }

    var shortUnit: String {
        units == .METRIC ? "m" : "ft"
    }

    var heightText: String {
        "\(valueText) \(shortUnit)"
    }

    var arrowSymbol: String {
        rising ? "▲" : "▼"
    }

    var unitWord: String {
        units == .METRIC ? "meters" : "feet"
    }

    var nextHeightText: String {
        guard let nextEvent else { return "" }
        return "\(rounded(nextEvent.height)) \(shortUnit)"
    }

    var remainingText: String {
        guard let nextEvent else { return "" }
        let seconds = max(0, nextEvent.time.timeIntervalSince(date))
        let totalMinutes = Int(seconds / 60)

        if totalMinutes < 60 {
            return "\(max(1, totalMinutes))M"
        }

        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        guard minutes > 0 else { return "\(hours)H" }

        return "\(hours)H:\(String(format: "%02d", minutes))M"
    }

    var nextEventTimeText: String {
        guard let nextEvent else { return "" }
        let time = DateFormatter.localizedString(
            from: nextEvent.time,
            dateStyle: .none,
            timeStyle: .short
        )
        if Calendar.current.isDate(nextEvent.time, inSameDayAs: date) {
            return time
        }
        let day = DateFormatter.localizedString(
            from: nextEvent.time,
            dateStyle: .short,
            timeStyle: .none
        )
        return "\(day) \(time)"
    }

    var nextEventSummary: String {
        guard let nextEvent else { return "" }
        return "next \(nextEvent.type) \(nextHeightText) in \(remainingText)"
    }

    var text: String {
        guard !unavailable else {
            return "I couldn't get the tide for \(station) right now."
        }

        let direction = rising ? "rising" : "falling"
        let reading = "\(rounded(height)) \(unitWord)"
        let isCurrent = abs(date.timeIntervalSinceNow) < 5 * 60

        let readingSentence: String
        if isCurrent {
            readingSentence = "The tide at \(station) is \(reading) and \(direction)."
        } else {
            readingSentence = "The tide at \(station) \(whenPhrase) will be \(reading) and \(direction)."
        }

        guard let nextEvent else {
            return readingSentence
        }

        let time = DateFormatter.localizedString(
            from: nextEvent.time,
            dateStyle: .none,
            timeStyle: .short
        )
        let nextSentence: String
        if isCurrent {
            nextSentence = "The next \(nextEvent.type) tide is \(rounded(nextEvent.height)) "
                + "\(unitWord) at \(time)."
        } else {
            nextSentence = "After that, the next \(nextEvent.type) tide is "
                + "\(rounded(nextEvent.height)) \(unitWord) at \(time)."
        }
        return readingSentence + " " + nextSentence
    }

    /// "at 3:00 PM", "tomorrow at 3:00 PM", "on Friday at 3:00 PM".
    private var whenPhrase: String {
        let time = DateFormatter.localizedString(
            from: date,
            dateStyle: .none,
            timeStyle: .short
        )

        if Calendar.current.isDateInToday(date) {
            return "at \(time)"
        }

        if Calendar.current.isDateInTomorrow(date) {
            return "tomorrow at \(time)"
        }

        let calendar = Calendar.current
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: Date()),
            to: calendar.startOfDay(for: date)
        ).day

        if let days, days > 0, days < 7 {
            let weekday = DateFormatter.localizedString(
                from: date,
                dateStyle: .full,
                timeStyle: .none
            )
            return "on \(weekday) at \(time)"
        }

        let day = DateFormatter.localizedString(
            from: date,
            dateStyle: .medium,
            timeStyle: .none
        )
        return "on \(day) at \(time)"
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
                date: now,
                station: shortName(station),
                height: 0,
                rising: true,
                units: units,
                nextEvent: nil,
                chart: nil,
                unavailable: true
            )
        }

        let minutes = now.timeInMinutesSinceMidnight()
        let height = tide.find(forTime: minutes)
        let rising = tide.tideDirection(forTime: minutes) == .rising
        let next = nextEvent(in: tide, kind: .next, after: now)

        return TideReport(
            tide: tide,
            date: now,
            station: shortName(tide.shortLocationName ?? station),
            height: height,
            rising: rising,
            units: units,
            nextEvent: next,
            chart: makeChart(tide: tide, now: now, height: height, units: units),
            unavailable: false
        )
    }

    /// Tide at a specific day and time, used by the "Tide at a time" shortcut.
    static func report(
        station: String,
        units: SDTideUnitsPref,
        at date: Date
    ) -> TideReport {
        report(station: station, units: units, now: date)
    }

    /// Every high and low on a specific day, for date-only requests such as
    /// "what's the tide tomorrow".
    static func dayReport(
        station: String,
        units: SDTideUnitsPref,
        date: Date
    ) -> String {
        let short = shortName(station)

        guard let tide = tide(station: station, units: units, now: date) else {
            return "I couldn't get the tide for \(short)."
        }

        let calendar = Calendar.current
        let events = tide.events
            .compactMap { event -> (Date, SDTideEvent)? in
                guard let time = event.eventTime,
                      calendar.isDate(time, inSameDayAs: date) else { return nil }
                return (time, event)
            }
            .sorted { $0.0 < $1.0 }

        guard !events.isEmpty else {
            return "I couldn't find any tide events for \(short) \(dayPhrase(date))."
        }

        let unitWord = units == .METRIC ? "meters" : "feet"
        let readings = events.map { time, event -> String in
            let clock = DateFormatter.localizedString(
                from: time,
                dateStyle: .none,
                timeStyle: .short
            )
            let height = String.tideRoundedValue(value: event.eventHeight)
            return "\(event.eventTypeDescription.lowercased()) \(height) \(unitWord) at \(clock)"
        }

        return "Tides at \(short) \(dayPhrase(date)): "
            + readings.joined(separator: ", ") + "."
    }

    private static func dayPhrase(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return "today" }
        if Calendar.current.isDateInTomorrow(date) { return "tomorrow" }

        let calendar = Calendar.current
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: Date()),
            to: calendar.startOfDay(for: date)
        ).day

        if let days, days > 0, days < 7 {
            return "on "
                + DateFormatter.localizedString(from: date, dateStyle: .full, timeStyle: .none)
        }
        return "on "
            + DateFormatter.localizedString(from: date, dateStyle: .medium, timeStyle: .none)
    }

    static func nextEventReport(
        kind: TideEventKind,
        station: String,
        units: SDTideUnitsPref,
        now: Date = Date()
    ) -> TideEventReport {        guard let tide = tide(station: station, units: units, now: now) else {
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

    private static func makeChart(
        tide: SDTide,
        now: Date,
        height: Float,
        units: SDTideUnitsPref
    ) -> TideChartData? {
        let rising = tide.tideDirection(forTime: now.timeInMinutesSinceMidnight()) == .rising

        let start: SDTideEvent?
        let end: SDTideEvent?
        if rising {
            start = event(of: .min, in: tide, before: now)
            end = event(of: .max, in: tide, after: now)
        } else {
            start = event(of: .max, in: tide, before: now)
            end = event(of: .min, in: tide, after: now)
        }

        guard let start,
              let end,
              let startTime = start.eventTime,
              let endTime = end.eventTime,
              endTime > startTime else {
            return nil
        }

        let low = min(start.eventHeight, end.eventHeight)
        let high = max(start.eventHeight, end.eventHeight)
        let span = high - low
        guard span > 0.0001 else { return nil }

        func normalized(_ value: Float) -> Double {
            Double(min(max((value - low) / span, 0), 1))
        }

        let total = endTime.timeIntervalSince(startTime)
        var points: [TideChartPoint] = [
            TideChartPoint(x: 0, y: normalized(start.eventHeight))
        ]

        let intervals = (tide.allIntervals ?? [])
            .filter { $0.time > startTime && $0.time < endTime }
        for interval in intervals {
            let x = interval.time.timeIntervalSince(startTime) / total
            points.append(TideChartPoint(x: x, y: normalized(interval.height)))
        }

        points.append(TideChartPoint(x: 1, y: normalized(end.eventHeight)))

        let nowX = min(max(now.timeIntervalSince(startTime) / total, 0), 1)
        let nowY = normalized(height)
        let shortUnit = units == .METRIC ? "m" : "ft"

        let startLabel = start.eventType == .min ? "Low" : "High"
        let endLabel = end.eventType == .min ? "Low" : "High"
        let startText = "\(startLabel) \(String.tideRoundedValue(value: start.eventHeight)) \(shortUnit)"
        let endText = "\(endLabel) \(String.tideRoundedValue(value: end.eventHeight)) \(shortUnit)"

        return TideChartData(
            points: points,
            nowX: nowX,
            nowY: nowY,
            startText: startText,
            endText: endText
        )
    }

    private static func event(
        of type: SDTideState,
        in tide: SDTide,
        after date: Date
    ) -> SDTideEvent? {
        tide.events.compactMap { event -> SDTideEvent? in
            guard let time = event.eventTime, time > date, event.eventType == type else {
                return nil
            }
            return event
        }
        .min { ($0.eventTime ?? .distantFuture) < ($1.eventTime ?? .distantFuture) }
    }

    private static func event(
        of type: SDTideState,
        in tide: SDTide,
        before date: Date
    ) -> SDTideEvent? {
        tide.events.compactMap { event -> SDTideEvent? in
            guard let time = event.eventTime, time < date, event.eventType == type else {
                return nil
            }
            return event
        }
        .max { ($0.eventTime ?? .distantPast) < ($1.eventTime ?? .distantPast) }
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
