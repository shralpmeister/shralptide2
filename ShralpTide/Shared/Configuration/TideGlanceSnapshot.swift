//
//  TideGlanceSnapshot.swift
//  ShralpTide
//
//  A small, precomputed data set for the Lock Screen widget. The app builds
//  this once per tide-data update; the widget provider only reads and slices it.
//

import Foundation
import ShralpTideFramework

struct TideGlanceSnapshot: Codable {
    static let schemaVersion = 4
    static let suiteName = "group.com.shralpsoftware.shared.config"
    static let storageKey = "tide_glance_snapshot"
    static let widgetKind = "TideLockScreenWidget"

    let version: Int
    let generatedAt: Date
    let stationName: String
    let shortStationName: String
    let units: String
    let entries: [TideGlanceDatum]

    var unitsPref: SDTideUnitsPref {
        units == "metric" ? .METRIC : .US
    }

    static func build(
        tide: SDTide,
        stationName: String?,
        units: SDTideUnitsPref,
        now: Date = Date(),
        futureEntryCount: Int = 96,
        step: TimeInterval = 15 * 60
    ) -> TideGlanceSnapshot {
        let low = tide.lowestTide.floatValue
        let high = tide.highestTide.floatValue
        let range = high - low

        // Fallback for dates with no bracketing events: the whole tide range.
        func rangeFraction(_ height: Float) -> Double {
            guard range > 0 else { return 0.5 }
            return Double(min(max((height - low) / range, 0), 1))
        }

        func glanceEvent(from event: SDTideEvent) -> TideGlanceEvent? {
            guard let time = event.eventTime else { return nil }
            return TideGlanceEvent(
                height: event.eventHeight,
                type: event.eventTypeDescription.lowercased(),
                time: time
            )
        }

        func nextEvent(from date: Date) -> TideGlanceEvent? {
            guard let event = try? tide.nextTide(from: date) else { return nil }
            return glanceEvent(from: event)
        }

        func previousEvent(before date: Date) -> TideGlanceEvent? {
            let earlier = tide.events.compactMap { event -> (Date, TideGlanceEvent)? in
                guard let time = event.eventTime, time < date else { return nil }
                guard let glance = glanceEvent(from: event) else { return nil }
                return (time, glance)
            }
            return earlier.max { $0.0 < $1.0 }?.1
        }

        func nextEvent(of type: SDTideState, after date: Date) -> TideGlanceEvent? {
            let upcoming = tide.events.compactMap { event -> (Date, TideGlanceEvent)? in
                guard let time = event.eventTime, time > date, event.eventType == type else {
                    return nil
                }
                guard let glance = glanceEvent(from: event) else { return nil }
                return (time, glance)
            }
            return upcoming.min { $0.0 < $1.0 }?.1
        }

        func previousEvent(of type: SDTideState, before date: Date) -> TideGlanceEvent? {
            let earlier = tide.events.compactMap { event -> (Date, TideGlanceEvent)? in
                guard let time = event.eventTime, time < date, event.eventType == type else {
                    return nil
                }
                guard let glance = glanceEvent(from: event) else { return nil }
                return (time, glance)
            }
            return earlier.max { $0.0 < $1.0 }?.1
        }

        /// Position of the current reading between the next low and the next
        /// high. The gauge always shows low on the left and high on the right,
        /// so it reads as a water-level gauge regardless of tide direction.
        func levelFraction(_ height: Float, low: TideGlanceEvent?, high: TideGlanceEvent?) -> Double {
            guard let low, let high else { return rangeFraction(height) }
            let span = high.height - low.height
            guard abs(span) > 0.0001 else { return 0.5 }
            return Double(min(max((height - low.height) / span, 0), 1))
        }

        func datum(at date: Date, height: Float, rising: Bool) -> TideGlanceDatum {
            let next = nextEvent(from: date)
            let previous = previousEvent(before: date)

            // Use the low and high that bracket the current level: the low it
            // rose from / is falling to, and the high it is rising to / fell
            // from. This keeps low on the left and high on the right while the
            // current reading is always between them.
            let low = rising
                ? previousEvent(of: .min, before: date)
                : nextEvent(of: .min, after: date)
            let high = rising
                ? nextEvent(of: .max, after: date)
                : previousEvent(of: .max, before: date)

            return TideGlanceDatum(
                date: date,
                height: height,
                rising: rising,
                tideFraction: levelFraction(height, low: low, high: high),
                previousEvent: previous,
                nextEvent: next,
                lowEvent: low,
                highEvent: high
            )
        }

        let currentMinutes = now.timeInMinutesSinceMidnight()
        let currentHeight = tide.find(forTime: currentMinutes)
        var entries: [TideGlanceDatum] = [
            datum(
                at: now,
                height: currentHeight,
                rising: tide.tideDirection(forTime: currentMinutes) == .rising
            )
        ]

        var nextDate = now.addingTimeInterval(step)
        let intervals = (tide.allIntervals ?? []).filter { $0.time > now }

        for interval in intervals {
            guard interval.time >= nextDate.addingTimeInterval(-60) else { continue }
            let minutes = interval.time.timeInMinutesSinceMidnight()
            entries.append(
                datum(
                    at: interval.time,
                    height: interval.height,
                    rising: tide.tideDirection(forTime: minutes) == .rising
                )
            )
            nextDate = interval.time.addingTimeInterval(step)
            if entries.count > futureEntryCount {
                break
            }
        }

        let shortName = tide.shortLocationName ?? "Tide"
        return TideGlanceSnapshot(
            version: schemaVersion,
            generatedAt: now,
            stationName: stationName ?? shortName,
            shortStationName: shortName,
            units: units == .METRIC ? "metric" : "US",
            entries: entries
        )
    }

    static func load(
        from defaults: UserDefaults? = UserDefaults(suiteName: suiteName)
    ) -> TideGlanceSnapshot? {
        guard let data = defaults?.data(forKey: storageKey) else { return nil }
        return try? JSONDecoder().decode(TideGlanceSnapshot.self, from: data)
    }

    static func save(
        _ snapshot: TideGlanceSnapshot,
        to defaults: UserDefaults? = UserDefaults(suiteName: suiteName)
    ) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults?.set(data, forKey: storageKey)
    }
}

struct TideGlanceDatum: Codable {
    let date: Date
    let height: Float
    let rising: Bool
    let tideFraction: Double
    let previousEvent: TideGlanceEvent?
    let nextEvent: TideGlanceEvent?
    let lowEvent: TideGlanceEvent?
    let highEvent: TideGlanceEvent?
}

struct TideGlanceEvent: Codable {
    let height: Float
    let type: String
    let time: Date
}
