//
//  WatchTideComplication.swift
//  WatchTideComplication
//
//  Watch-face complications and Smart Stack widgets backed by WidgetKit,
//  replacing the ClockKit ComplicationController. The rectangular slot draws
//  the day's tide graph with the tide text above it; the circular slot shows
//  the graph alone, mirroring the old graphic* templates.
//
//  Accessory widgets can render in a vibrant/tinted mode that flattens
//  full-colour fills, so the graph switches to tint-friendly styling when the
//  rendering mode isn't full colour.
//

import RelevanceKit
import WidgetKit
import SwiftUI
import WatchTideFramework

private let appGroupSuite = "group.com.shralpsoftware.shared.config"
private let defaultStation = "La Jolla (Scripps Institution Wharf), California"

// MARK: - Entry

struct TideEntry: TimelineEntry {
    let date: Date
    let units: SDTideUnitsPref
    let height: Float
    let direction: SDTideStateRiseFall
    let nextEvent: SDTideEvent?
    let stationName: String
    let fullStationName: String
    let tide: SDTide
    let usageProfile: TideUsageProfile

    /// Rank this entry in the Smart Stack. The next high or low tide is the
    /// anchor: get more relevant as it approaches, and give a little extra
    /// weight to a large swing or an event during daylight hours.
    var relevance: TimelineEntryRelevance? {
        guard let event = nextEvent, let eventTime = event.eventTime else { return nil }
        let secondsUntil = eventTime.timeIntervalSince(date)
        guard secondsUntil > 0 else { return nil }

        let hoursUntil = secondsUntil / 3600
        var score: Float
        switch hoursUntil {
        case ..<0.5:
            score = 10
        case ..<1:
            score = 8
        case ..<3:
            score = 5
        case ..<6:
            score = 2
        default:
            score = 0
        }

        if score > 0 {
            let largeSwing: Float = units == .METRIC ? 0.6 : 2.0
            if abs(event.eventHeight - height) >= largeSwing {
                score += 2
            }

            let eventHour = Calendar.current.component(.hour, from: eventTime)
            if (6..<21).contains(eventHour) {
                score += 1
            }
        }

        let entryHour = Calendar.current.component(.hour, from: date)
        score += usageProfile.boost(forHour: entryHour)

        return TimelineEntryRelevance(
            score: score,
            duration: min(max(secondsUntil, 15 * 60), 60 * 60)
        )
    }
}

extension TideEntry {
    private static let weekdayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter
    }()

    var heightText: String {
        String.tideFormatStringSmall(value: height, units: units)
    }

    var heightValueText: String {
        String.tideRoundedValue(value: height)
    }

    var unitShortText: String {
        units == .METRIC ? "m" : "ft"
    }

    var lowHeightText: String {
        guard let event = cycleLow else { return "–" }
        return String.tideRoundedValue(value: event.eventHeight)
    }

    var highHeightText: String {
        guard let event = cycleHigh else { return "–" }
        return String.tideRoundedValue(value: event.eventHeight)
    }

    var arrowSymbol: String {
        direction == .falling ? String.DownSymbol : String.UpSymbol
    }

    var nextEventHeadline: String? {
        guard let event = nextEvent else { return nil }
        let eventHeight = String.tideFormatStringSmall(value: event.eventHeight, units: units)
        return "\(event.eventTypeDescription) \(eventHeight)"
    }

    var nextEventTimeText: String? {
        guard let eventTime = nextEvent?.eventTime else { return nil }
        let sameDay = Calendar.current.isDate(eventTime, inSameDayAs: date)
        let time = sameDay
            ? nextEvent?.eventTimeNativeFormat ?? ""
            : "\(Self.weekdayFormatter.string(from: eventTime)) \(nextEvent?.eventTimeNativeFormat ?? "")"
        return "at \(time)"
    }

    var nextEventText: String {
        guard let event = nextEvent, let eventTime = event.eventTime else {
            return "No upcoming tide"
        }
        let eventHeight = String.tideFormatStringSmall(value: event.eventHeight, units: units)
        let eventType = event.eventTypeDescription.lowercased()
        let sameDay = Calendar.current.isDate(eventTime, inSameDayAs: date)
        let time = sameDay
            ? event.eventTimeNativeFormat
            : "\(Self.weekdayFormatter.string(from: eventTime)) \(event.eventTimeNativeFormat)"
        return "\(eventHeight) \(eventType) at \(time)"
    }

    /// Current-to-next part of the rectangular chart caption.
    var chartCurrentToNextText: String {
        guard let event = nextEvent else { return "\(heightText) \(arrowSymbol)" }
        let eventHeight = String.tideFormatStringSmall(value: event.eventHeight, units: units)
        return "\(heightText) \(arrowSymbol) → \(eventHeight)"
    }

    /// Compact hours/minutes until the next event, or nil if there is none.
    var remainingParts: (hours: String?, minutes: String?)? {
        guard let eventTime = nextEvent?.eventTime else { return nil }
        let seconds = max(0, eventTime.timeIntervalSince(date))
        let totalMinutes = Int(seconds / 60)

        if totalMinutes < 60 {
            return (nil, "\(max(1, totalMinutes))")
        }

        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if minutes == 0 {
            return ("\(hours)", nil)
        }

        return ("\(hours)", String(format: "%02d", minutes))
    }

    /// The low and high that bracket the current level, so the circular
    /// complication reads as a water level gauge: low at the start of the
    /// ring, high at the end. When falling, the high it fell from is used;
    /// when rising, the high it is heading toward.
    var cycleLow: SDTideEvent? {
        direction == .falling
            ? nextEvent(of: .min, after: date)
            : previousEvent(of: .min, before: date)
    }

    var cycleHigh: SDTideEvent? {
        direction == .falling
            ? previousEvent(of: .max, before: date)
            : nextEvent(of: .max, after: date)
    }

    var levelFraction: CGFloat {
        guard let low = cycleLow, let high = cycleHigh else { return 0.5 }
        let lowValue = CGFloat(low.eventHeight)
        let highValue = CGFloat(high.eventHeight)
        let span = highValue - lowValue
        guard abs(span) > 0.0001 else { return 0.5 }
        return min(max((CGFloat(height) - lowValue) / span, 0), 1)
    }

    private func nextEvent(of type: SDTideState, after date: Date) -> SDTideEvent? {
        tide.events.compactMap { event -> SDTideEvent? in
            guard let time = event.eventTime, time > date, event.eventType == type else {
                return nil
            }
            return event
        }
        .min { lhs, rhs in
            (lhs.eventTime ?? .distantFuture) < (rhs.eventTime ?? .distantFuture)
        }
    }

    private func previousEvent(of type: SDTideState, before date: Date) -> SDTideEvent? {
        tide.events.compactMap { event -> SDTideEvent? in
            guard let time = event.eventTime, time < date, event.eventType == type else {
                return nil
            }
            return event
        }
        .max { lhs, rhs in
            (lhs.eventTime ?? .distantPast) < (rhs.eventTime ?? .distantPast)
        }
    }
}

/// Hours/minutes with smaller unit letters: 3H 25M.
private struct RemainingTimeText: View {
    let hours: String?
    let minutes: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            if let hours {
                Text(hours)
                Text("H")
                    .font(.system(size: 8, weight: .semibold))
            }

            if hours != nil, minutes != nil {
                Text(" ")
            }

            if let minutes {
                Text(minutes)
                Text("M")
                    .font(.system(size: 8, weight: .semibold))
            }
        }
    }
}

// MARK: - Data

private func shortName(for name: String) -> String {
    let index = name.firstIndex(of: ",") ?? name.endIndex
    return String(name[..<index])
}

private func configureTideHarmonics() {
    let frameworkBundle = Bundle(for: SDTideFactory.self)
    let harmonics = [
        "harmonics-20040614-wxtide",
        "harmonics-dwf-20081228-free",
        "harmonics-dwf-20081228-nonfree",
    ]
    .compactMap { frameworkBundle.path(forResource: $0, ofType: "tcd") }
    .joined(separator: ":")
    setenv("HFILE_PATH", harmonics, 1)
}

private struct TideDataBuilder {
    let station: String
    let units: SDTideUnitsPref
    let usageProfile: TideUsageProfile

    func makeEntries(for family: WidgetFamily) -> [TideEntry] {
        makeEntries(from: makeTide(), denseUntil: denseEnd(for: family))
    }

    /// The corner view is much more expensive to draw than the circle or the
    /// rectangle, so it only gets quarter-hourly entries for the next few
    /// hours and then hourly ones. The other families stay quarter-hourly
    /// across the whole horizon.
    private func denseEnd(for family: WidgetFamily) -> Date {
        let now = Date()
        return family == .accessoryCorner
            ? now.addingTimeInterval(4 * 60 * 60)
            : now.addingTimeInterval(12 * 60 * 60)
    }

    func makeEntries(from tide: SDTide, denseUntil: Date) -> [TideEntry] {
        let short = shortName(for: station)
        let now = Date()
        let horizon = now.addingTimeInterval(12 * 60 * 60)

        var entries: [TideEntry] = []
        var nextDate = now.addingTimeInterval(-15 * 60)
        for interval in (tide.allIntervals ?? []) where interval.time >= nextDate && interval.time <= horizon {
            let intervalDate = interval.time.intervalStartDate()
            entries.append(
                TideEntry(
                    date: intervalDate,
                    units: units,
                    height: interval.height,
                    direction: tide.tideDirection(forTime: interval.time.timeInMinutesSinceMidnight()),
                    nextEvent: try? tide.nextTide(from: interval.time),
                    stationName: short,
                    fullStationName: station,
                    tide: tide,
                    usageProfile: usageProfile
                )
            )
            let step: TimeInterval = interval.time < denseUntil ? 15 * 60 : 60 * 60
            nextDate = interval.time.addingTimeInterval(step)
        }
        return entries.isEmpty ? [placeholderEntry()] : entries
    }

    func placeholderEntry() -> TideEntry {
        let now = Date()
        let isMetric = units == .METRIC
        return TideEntry(
            date: now,
            units: units,
            height: isMetric ? 1.0 : 3.26,
            direction: .rising,
            nextEvent: SDTideEvent(
                time: now.addingTimeInterval(3600),
                event: .max,
                andHeight: isMetric ? 1.4 : 4.6
            ),
            stationName: shortName(for: station),
            fullStationName: station,
            tide: makeTide(),
            usageProfile: usageProfile
        )
    }

    func makeTide() -> SDTide {
        let tides = SDTideFactory.tides(
            forStationName: station,
            withInterval: 900,
            forDays: 2,
            withUnits: units,
            from: Date().startOfDay()
        )
        return SDTide(byCombiningTides: tides)
    }
}

private func units(from preference: String) -> SDTideUnitsPref {
    preference == "metric" ? .METRIC : .US
}

// MARK: - Providers

/// The tide widget follows the station selected in the watch app.
struct Provider: TimelineProvider {
    @AppStorage("units_preference", store: UserDefaults(suiteName: appGroupSuite))
    private var unitsPreference = "US"

    @AppStorage("selected_station", store: UserDefaults(suiteName: appGroupSuite))
    private var selectedStation = defaultStation

    init() {
        configureTideHarmonics()
    }

    private var builder: TideDataBuilder {
        let station = selectedStation.isEmpty ? defaultStation : selectedStation
        return TideDataBuilder(
            station: station,
            units: units(from: unitsPreference),
            usageProfile: TideUsageProfile.load()
        )
    }

    func placeholder(in context: Context) -> TideEntry {
        builder.placeholderEntry()
    }

    func getSnapshot(in context: Context, completion: @escaping (TideEntry) -> Void) {
        completion(builder.makeEntries(for: context.family).first ?? builder.placeholderEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TideEntry>) -> Void) {
        let entries = builder.makeEntries(for: context.family)
        let refresh = entries.last?.date.addingTimeInterval(15 * 60)
            ?? Date.now.addingTimeInterval(15 * 60)
        completion(Timeline(entries: entries, policy: .after(refresh)))
    }

    /// watchOS 11+ proactive Smart Stack relevance. On watchOS 10 the
    /// per-entry `TimelineEntryRelevance` still ranks the widget.
    @available(watchOS 11.0, *)
    func relevance() async -> WidgetRelevance<Void> {
        let tide = builder.makeTide()
        let now = Date()
        let tideContexts = tide.events
            .compactMap { event -> RelevantContext? in
                guard let time = event.eventTime, time > now else { return nil }
                return .date(
                    from: time.addingTimeInterval(-30 * 60),
                    to: time.addingTimeInterval(30 * 60)
                )
            }
            .prefix(4)

        let planningContexts = TideUsageProfile.load()
            .planningIntervals(from: now)
            .map { RelevantContext.date(from: $0.start, to: $0.end) }

        let contexts = Array(tideContexts) + planningContexts
        return WidgetRelevance(
            contexts.map { WidgetRelevanceAttribute(context: $0) }
        )
    }
}

// MARK: - Chart

/// Precomputed geometry for the complication graph, mirroring the app's
/// ChartUtils.calculateDimensions: the curve is scaled against a zero baseline
/// (ymin = lowest - 1, ymax = highest + 1) rather than stretched to fill.
private struct TideLayout {
    let width: CGFloat
    let height: CGFloat
    let points: [CGPoint]
    let sunRanges: [(CGFloat, CGFloat)]
    let moonRanges: [(CGFloat, CGFloat)]
    let cursorX: CGFloat?
    let baselineY: CGFloat?
    let zeroVisible: Bool

    init(tide: SDTide, date: Date, size: CGSize) {
        width = size.width
        height = size.height

        let start = date.startOfDay()
        let hours = 24
        let totalSeconds = Double(hours) * 3600
        let startSeconds = start.timeIntervalSince1970

        func xFraction(_ time: Date) -> CGFloat {
            let fraction = (time.timeIntervalSince1970 - startSeconds) / totalSeconds
            return CGFloat(min(max(fraction, 0), 1))
        }

        let dayEnd = startSeconds + totalSeconds
        let intervals = (tide.allIntervals ?? []).filter {
            let time = $0.time.timeIntervalSince1970
            return time >= startSeconds && time < dayEnd
        }

        // Same scaling the app's chart uses.
        let allHeights = (tide.allIntervals ?? []).map { Double($0.height) }
        let lowest = allHeights.min() ?? 0
        let highest = allHeights.max() ?? 1
        let ymin = lowest - 1
        let ymax = highest + 1
        let yratio = size.height / CGFloat(max(ymax - ymin, 0.0001))
        let yoffset = size.height + CGFloat(ymin) * yratio

        func y(_ value: Float) -> CGFloat {
            yoffset - CGFloat(value) * yratio
        }

        points = intervals.map { interval in
            CGPoint(x: size.width * xFraction(interval.time), y: y(interval.height))
        }

        // The chart draws its zero line when it falls inside the plot.
        zeroVisible = yoffset <= size.height && yoffset >= 0
        baselineY = zeroVisible ? yoffset : nil

        sunRanges = Self.ranges(
            from: tide.sunriseSunsetEvents ?? [], rise: .sunrise, set: .sunset,
            start: start, totalSeconds: totalSeconds, width: size.width
        )
        moonRanges = Self.ranges(
            from: tide.moonriseMoonsetEvents ?? [], rise: .moonrise, set: .moonset,
            start: start, totalSeconds: totalSeconds, width: size.width
        )
        cursorX = size.width * xFraction(date)
    }

    private static func ranges(
        from events: [SDTideEvent],
        rise: SDTideState,
        set: SDTideState,
        start: Date,
        totalSeconds: Double,
        width: CGFloat
    ) -> [(CGFloat, CGFloat)] {
        func x(_ time: Date) -> CGFloat {
            let fraction = (time.timeIntervalSince1970 - start.timeIntervalSince1970) / totalSeconds
            return width * CGFloat(min(max(fraction, 0), 1))
        }

        var result: [(CGFloat, CGFloat)] = []
        var riseTime: Date?
        for event in events {
            guard let time = event.eventTime else { continue }
            if event.eventType == rise {
                riseTime = time
            } else if event.eventType == set, let begin = riseTime {
                result.append((x(begin), x(time)))
                riseTime = nil
            }
        }
        return result
    }

    var linePath: Path {
        Path { path in
            guard let first = points.first else { return }
            path.move(to: first)
            for point in points.dropFirst() {
                path.addLine(to: point)
            }
        }
    }

    /// Tide area closed at the bottom of the plot, as the app's drawTideLevel
    /// does — the zero line is drawn on top and can sit above the fill's base.
    var areaPath: Path {
        let floor = height
        return Path { path in
            guard let first = points.first, let last = points.last else { return }
            path.move(to: CGPoint(x: first.x, y: floor))
            path.addLine(to: first)
            for point in points.dropFirst() {
                path.addLine(to: point)
            }
            path.addLine(to: CGPoint(x: last.x, y: floor))
            path.closeSubpath()
        }
    }

    var baselinePath: Path? {
        guard let baselineY else { return nil }
        return Path { path in
            path.move(to: CGPoint(x: 0, y: baselineY))
            path.addLine(to: CGPoint(x: width, y: baselineY))
        }
    }

    func bandPath(_ ranges: [(CGFloat, CGFloat)]) -> Path {
        Path { path in
            for range in ranges where range.1 > range.0 {
                path.addRect(CGRect(x: range.0, y: 0, width: range.1 - range.0, height: height))
            }
        }
    }

    var cursorPath: Path {
        Path { path in
            guard let x = cursorX else { return }
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x, y: height))
        }
    }
}

/// Tide graph for the complication. Safe custom drawing (no force unwraps in
/// the widget's render path) with two presentations:
///  - full colour faces: the app's colours — cyan tide fill, daylight and
///    moonlight bands, red "now" cursor
///  - tinted faces: minimal decoration, just shades of the tint (their alpha is
///    used as a mask, so bands would read as grey blocks)
private struct TideGraph: View {
    let tide: SDTide
    let date: Date

    @Environment(\.widgetRenderingMode) private var renderingMode

    private var isFullColor: Bool { renderingMode == .fullColor }

    var body: some View {
        GeometryReader { proxy in
            let layout = TideLayout(tide: tide, date: date, size: proxy.size)
            ZStack {
                if isFullColor {
                    layout.bandPath(layout.sunRanges)
                        .fill(Color(red: 0.04, green: 0.27, blue: 0.61))
                    layout.bandPath(layout.moonRanges)
                        .fill(Color.white.opacity(0.20))
                }
                layout.areaPath
                    .fill(isFullColor ? Color(red: 0, green: 1, blue: 1).opacity(0.7)
                                      : Color.primary.opacity(0.18))
                layout.linePath
                    .stroke(isFullColor ? Color(red: 0, green: 1, blue: 1) : Color.primary,
                            style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
                if let baseline = layout.baselinePath {
                    baseline.stroke(
                        isFullColor ? Color.white.opacity(0.85) : Color.primary.opacity(0.55),
                        lineWidth: 1
                    )
                }
                layout.cursorPath
                    .stroke(isFullColor ? Color.red : Color.primary.opacity(0.7),
                            lineWidth: isFullColor ? 1.5 : 1)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Circular tide gauge: the same semicircular accessory gauge used by the Lock
/// Screen widget, with the direction above the current height in the middle.
/// The cycle's low and high don't fit in a watch-face circle, so the arc alone
/// communicates where the tide sits between them.
private struct TideCircularGauge: View {
    let entry: TideEntry

    @Environment(\.widgetRenderingMode) private var renderingMode

    private var accentColor: Color {
        renderingMode == .fullColor
            ? Color(red: 0, green: 1, blue: 1)
            : .primary
    }

    var body: some View {
        GeometryReader { proxy in
            let diameter = min(proxy.size.width, proxy.size.height)

            Gauge(value: entry.levelFraction, in: 0...1) {
                EmptyView()
            } currentValueLabel: {
                VStack(spacing: -2) {
                    Text(entry.arrowSymbol)
                        .font(
                            .system(
                                size: max(8, diameter * 0.18),
                                weight: .bold
                            )
                        )
                        .foregroundStyle(accentColor)
                    Text(entry.heightText)
                        .font(
                            .system(
                                size: max(8, diameter * 0.24),
                                weight: .bold,
                                design: .rounded
                            )
                        )
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            .gaugeStyle(.accessoryCircular)
            .tint(accentColor)
            .frame(width: diameter, height: diameter)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "Tide \(entry.heightText), \(entry.direction == .falling ? "falling" : "rising")"
        )
    }
}

// MARK: - Views

struct WatchTideComplicationEntryView: View {
    var entry: TideEntry

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    /// Deep link back to the station shown in this widget.
    private var destinationURL: URL? {
        var components = URLComponents()
        components.scheme = "shralp"
        components.host = "location"
        components.queryItems = [URLQueryItem(name: "name", value: entry.fullStationName)]
        return components.url
    }

    private var isFullColor: Bool { renderingMode == .fullColor }

    private var accentColor: Color {
        isFullColor ? Color(red: 0, green: 1, blue: 1) : .primary
    }

    var body: some View {
        content
            .widgetURL(destinationURL)
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryCircular:
            circular
        case .accessoryRectangular:
            rectangular
        case .accessoryInline:
            Text("\(entry.heightText) \(entry.arrowSymbol)")
        case .accessoryCorner:
            corner
        default:
            rectangular
        }
    }

    private var circular: some View {
        TideCircularGauge(entry: entry)
            .modifier(WatchAccessoryBackground())
    }

    private var rectangular: some View {
        GeometryReader { proxy in
            rectangularLayout(height: proxy.size.height)
        }
        .modifier(SmartStackBackground())
    }

    /// Smart Stack gets the text hierarchy; the shorter watch-face
    /// rectangular complication keeps the tide chart.
    @ViewBuilder
    private func rectangularLayout(height: CGFloat) -> some View {
        let available = height - 12
        if available >= 56 {
            expandedRectangularLayout(available: available)
        } else {
            compactTextRectangularLayout
        }
    }

    private func expandedRectangularLayout(available: CGFloat) -> some View {
        let heroSize: CGFloat = available >= 74 ? 28 : 22

        return VStack(alignment: .leading, spacing: 0) {
            Text(entry.stationName)
                .font(.caption2)
                .foregroundStyle(isFullColor ? Color.white.opacity(0.75) : Color.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(entry.heightText)
                    .font(.system(size: heroSize, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.45)
                Text(entry.arrowSymbol)
                    .font(.system(size: heroSize * 0.55, weight: .bold))
                    .foregroundStyle(accentColor)
            }

            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(entry.nextEventHeadline ?? "No upcoming tide")
                if let parts = entry.remainingParts {
                    Text("in")
                    RemainingTimeText(hours: parts.hours, minutes: parts.minutes)
                }
            }
            .font(.caption2)
            .foregroundStyle(isFullColor ? Color.white.opacity(0.8) : Color.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.65)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(isFullColor ? Color.white : Color.primary)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
    }

    private var compactTextRectangularLayout: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(entry.heightText)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(entry.arrowSymbol)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(accentColor)
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(entry.nextEventHeadline ?? "No upcoming tide")
                if let parts = entry.remainingParts {
                    Text("in")
                    RemainingTimeText(hours: parts.hours, minutes: parts.minutes)
                }
            }
            .font(.caption2)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
        .foregroundStyle(isFullColor ? Color.white : Color.primary)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private var corner: some View {
        if #available(watchOS 10.0, *) {
            cornerContent
                .containerBackground(for: .widget) {
                    AccessoryWidgetBackground()
                }
        } else {
            ZStack {
                AccessoryWidgetBackground()
                cornerContent
            }
        }
    }

    private var cornerContent: some View {
        (
            Text(entry.heightValueText)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(accentColor)
            + Text(entry.unitShortText)
                .font(.system(size: 7, weight: .semibold, design: .rounded))
                .foregroundStyle(accentColor)
            + Text(entry.arrowSymbol)
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(accentColor)
        )
        .widgetAccentable()
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .widgetCurvesContent()
        .widgetLabel {
            Gauge(value: entry.levelFraction, in: 0...1) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            } minimumValueLabel: {
                Text(entry.lowHeightText)
                    .font(.system(size: 8, weight: .semibold, design: .rounded))
            } maximumValueLabel: {
                Text(entry.highHeightText)
                    .font(.system(size: 8, weight: .semibold, design: .rounded))
            }
            .gaugeStyle(.accessoryLinearCapacity)
            .tint(accentColor)
        }
    }
}

struct TideChartEntryView: View {
    var entry: TideEntry

    @Environment(\.widgetRenderingMode) private var renderingMode

    private var isFullColor: Bool { renderingMode == .fullColor }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(entry.chartCurrentToNextText)
                if let parts = entry.remainingParts {
                    RemainingTimeText(hours: parts.hours, minutes: parts.minutes)
                }
            }
            .font(.caption2)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            TideGraph(tide: entry.tide, date: entry.date)
        }
        .foregroundStyle(isFullColor ? Color.white : Color.primary)
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .modifier(SmartStackBackground())
    }
}

struct TideNextEventEntryView: View {
    var entry: TideEntry

    @Environment(\.widgetRenderingMode) private var renderingMode

    private var isFullColor: Bool { renderingMode == .fullColor }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(entry.stationName)
                .font(.caption2)
                .foregroundStyle(isFullColor ? Color.white.opacity(0.75) : Color.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            if let headline = entry.nextEventHeadline {
                Text(headline)
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text("in")
                    if let parts = entry.remainingParts {
                        RemainingTimeText(hours: parts.hours, minutes: parts.minutes)
                    }
                    Text("· now \(entry.heightText) \(entry.arrowSymbol)")
                }
                .font(.caption2)
                .foregroundStyle(isFullColor ? Color.white.opacity(0.8) : Color.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            } else {
                Text("No upcoming tide")
                    .font(.headline)
                    .minimumScaleFactor(0.6)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(isFullColor ? Color.white : Color.primary)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .modifier(SmartStackBackground())
    }
}

/// Accessory background for the circular complication. Adopting
/// containerBackground avoids the watchOS 10 background warning.
private struct WatchAccessoryBackground: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(watchOS 10.0, *) {
            content.containerBackground(for: .widget) {
                AccessoryWidgetBackground()
            }
        } else {
            ZStack {
                AccessoryWidgetBackground()
                content
            }
        }
    }
}

/// The system uses this background only in the Smart Stack, not on a watch
/// face. It keeps the graph legible against the stack's glass material.
private struct SmartStackBackground: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(watchOS 10.0, *) {
            content.containerBackground(for: .widget) {
                LinearGradient(
                    colors: [
                        Color(red: 0.02, green: 0.16, blue: 0.28),
                        Color.black,
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        } else {
            content
        }
    }
}

// MARK: - Widget

/// Shows the station selected in the watch app. The timeline carries
/// relevance so the stack can surface the widget around tide changes, and the
/// same widget supplies the watch-face complications.
struct WatchTideComplication: Widget {
    let kind = "WatchTideComplication"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            WatchTideComplicationEntryView(entry: entry)
        }
        .configurationDisplayName("Tide Now")
        .description("The current tide height and the next tide event on your watch face.")
        .contentMarginsDisabled()
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

struct TideChartComplication: Widget {
    let kind = "TideChartComplication"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            TideChartEntryView(entry: entry)
        }
        .configurationDisplayName("Tide Chart")
        .description("The day's tide graph with the next tide event.")
        .contentMarginsDisabled()
        .supportedFamilies([.accessoryRectangular])
    }
}

struct TideNextEventComplication: Widget {
    let kind = "TideNextEventComplication"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            TideNextEventEntryView(entry: entry)
        }
        .configurationDisplayName("Tide Next Event")
        .description("The next high or low tide, with the current reading.")
        .contentMarginsDisabled()
        .supportedFamilies([.accessoryRectangular])
    }
}

// MARK: - Previews

private var previewTideEntry: TideEntry {
    TideDataBuilder(
        station: defaultStation,
        units: .US,
        usageProfile: TideUsageProfile()
    )
    .placeholderEntry()
}

#Preview(as: .accessoryCorner) {
    WatchTideComplication()
} timeline: {
    previewTideEntry
}

#Preview(as: .accessoryCircular) {
    WatchTideComplication()
} timeline: {
    previewTideEntry
}

#Preview(as: .accessoryRectangular) {
    WatchTideComplication()
} timeline: {
    previewTideEntry
}

#Preview(as: .accessoryRectangular) {
    TideChartComplication()
} timeline: {
    previewTideEntry
}

#Preview(as: .accessoryRectangular) {
    TideNextEventComplication()
} timeline: {
    previewTideEntry
}

#Preview(as: .accessoryInline) {
    WatchTideComplication()
} timeline: {
    previewTideEntry
}

#Preview("Corner - late timeline", as: .accessoryCorner) {
    WatchTideComplication()
} timeline: {
    for entry in TideDataBuilder(
        station: defaultStation,
        units: .US,
        usageProfile: TideUsageProfile()
    )
    .makeEntries(for: .accessoryCorner)
    .suffix(6) {
        entry
    }
}
