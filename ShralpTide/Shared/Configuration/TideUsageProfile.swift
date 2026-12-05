//
//  TideUsageProfile.swift
//  ShralpTide
//
//  Passive, on-device usage signals for Smart Stack relevance. No permission
//  prompts and no raw event log: just hour-of-day histograms kept in the app
//  group so the widget extension can read them.
//

import Foundation

struct TideUsageProfile: Codable {
    static let suiteName = "group.com.shralpsoftware.shared.config"
    static let storageKey = "tide_usage_profile"

    private static let openThrottle: TimeInterval = 30 * 60
    private static let tapThrottle: TimeInterval = 5 * 60
    private static let decayInterval: TimeInterval = 60 * 24 * 60 * 60

    /// 24 buckets, indexed by local hour.
    var openHours: [Int]
    var tapHours: [Int]

    var lastRecordedOpen: Date?
    var lastRecordedTap: Date?
    var lastDecayed: Date?

    init() {
        openHours = Array(repeating: 0, count: 24)
        tapHours = Array(repeating: 0, count: 24)
    }

    // MARK: - Storage

    static func load(
        from defaults: UserDefaults? = UserDefaults(suiteName: suiteName)
    ) -> TideUsageProfile {
        guard let data = defaults?.data(forKey: storageKey),
              var profile = try? JSONDecoder().decode(TideUsageProfile.self, from: data)
        else {
            return TideUsageProfile()
        }
        profile.normalize()
        return profile
    }

    private mutating func normalize() {
        if openHours.count != 24 {
            openHours = Array(repeating: 0, count: 24)
        }
        if tapHours.count != 24 {
            tapHours = Array(repeating: 0, count: 24)
        }
    }

    static func save(
        _ profile: TideUsageProfile,
        to defaults: UserDefaults? = UserDefaults(suiteName: suiteName)
    ) {
        guard let data = try? JSONEncoder().encode(profile) else { return }
        defaults?.set(data, forKey: storageKey)
    }

    var encodedData: Data? {
        try? JSONEncoder().encode(self)
    }

    /// Merge the phone's profile into the watch's. Counts are combined with max
    /// rather than sum so repeated application-context deliveries are idempotent.
    static func merge(from data: Data) {
        guard var phone = try? JSONDecoder().decode(TideUsageProfile.self, from: data) else {
            return
        }
        phone.normalize()

        var local = load()
        local.openHours = zip(local.openHours, phone.openHours).map { max($0, $1) }
        local.tapHours = zip(local.tapHours, phone.tapHours).map { max($0, $1) }
        save(local)
    }

    static func reset() {
        UserDefaults(suiteName: suiteName)?.removeObject(forKey: storageKey)
    }

    // MARK: - Recording

    static func recordAppOpen(at date: Date = Date()) {
        var profile = load()
        if let last = profile.lastRecordedOpen,
           date.timeIntervalSince(last) < openThrottle {
            return
        }
        profile.lastRecordedOpen = date
        profile.decayIfNeeded(now: date)
        profile.openHours[Calendar.current.component(.hour, from: date)] += 1
        save(profile)
    }

    static func recordWidgetTap(at date: Date = Date()) {
        var profile = load()
        if let last = profile.lastRecordedTap,
           date.timeIntervalSince(last) < tapThrottle {
            return
        }
        profile.lastRecordedTap = date
        profile.decayIfNeeded(now: date)
        profile.tapHours[Calendar.current.component(.hour, from: date)] += 1
        save(profile)
    }

    private mutating func decayIfNeeded(now: Date) {
        guard let lastDecayed else {
            self.lastDecayed = now
            return
        }
        guard now.timeIntervalSince(lastDecayed) >= Self.decayInterval else { return }
        openHours = openHours.map { $0 / 2 }
        tapHours = tapHours.map { $0 / 2 }
        self.lastDecayed = now
    }

    // MARK: - Scoring

    /// Weighted engagement per hour. A widget tap is worth more than an app
    /// open because it is a deliberate request for tide information.
    private var engagementHours: [Int] {
        (0..<24).map { openHours[$0] + tapHours[$0] * 2 }
    }

    /// The top two hours with enough signal to be useful.
    var planningHours: [Int] {
        engagementHours.enumerated()
            .filter { $0.element >= 3 }
            .sorted { $0.element > $1.element }
            .prefix(2)
            .map(\.offset)
    }

    /// A small bonus on top of the tide-event score. It is deliberately capped
    /// so behavior can influence ordering without overwhelming the tide.
    func boost(forHour hour: Int) -> Float {
        guard (0..<24).contains(hour) else { return 0 }
        let ranked = planningHours
        guard let best = ranked.first else { return 0 }
        if hour == best { return 2 }
        if ranked.count > 1, hour == ranked[1] { return 1 }
        return 0
    }

    /// Date windows for the next few days around the user's planning hours.
    func planningIntervals(from date: Date, days: Int = 2) -> [DateInterval] {
        let hours = planningHours
        guard !hours.isEmpty else { return [] }

        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)

        return (0..<days).flatMap { offset -> [DateInterval] in
            guard let day = calendar.date(byAdding: .day, value: offset, to: startOfDay) else {
                return []
            }
            return hours.compactMap { hour in
                guard let start = calendar.date(
                    bySettingHour: hour,
                    minute: 0,
                    second: 0,
                    of: day
                ) else {
                    return nil
                }
                let interval = DateInterval(
                    start: start.addingTimeInterval(-15 * 60),
                    end: start.addingTimeInterval(45 * 60)
                )
                return interval.end > date ? interval : nil
            }
        }
    }
}
