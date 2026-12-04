//
//  WatchTideComplication.swift
//  WatchTideComplication
//
//  Watch-face complications backed by WidgetKit, replacing the ClockKit
//  ComplicationController. The rectangular and circular slots reuse the same
//  ChartView/WatchChartView the full-screen watch app draws, with the tide
//  text above the graph, mirroring the old graphic* templates.
//
//  Accessory widgets render in a vibrant mode that flattens full-colour fills
//  (the chart's black background became white, swallowing the curve), so the
//  chart is rasterised and requested in full colour where the OS supports it.
//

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
    let tide: SDTide
}

// MARK: - Provider

struct Provider: TimelineProvider {
    @AppStorage("units_preference", store: UserDefaults(suiteName: appGroupSuite))
    private var unitsPreference = "US"

    @AppStorage("selected_station", store: UserDefaults(suiteName: appGroupSuite))
    private var selectedStation = defaultStation

    init() {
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

    private var units: SDTideUnitsPref {
        unitsPreference == "metric" ? .METRIC : .US
    }

    private var stationName: String {
        selectedStation.isEmpty ? defaultStation : selectedStation
    }

    private func shortName(for name: String) -> String {
        let index = name.firstIndex(of: ",") ?? name.endIndex
        return String(name[..<index])
    }

    private func tide() -> SDTide {
        let tides = SDTideFactory.tides(
            forStationName: stationName,
            withInterval: 900,
            forDays: 2,
            withUnits: units,
            from: Date().startOfDay()
        )
        return SDTide(byCombiningTides: tides)
    }

    private func placeholderEntry() -> TideEntry {
        let now = Date()
        return TideEntry(
            date: now,
            units: .US,
            height: 3.26,
            direction: .rising,
            nextEvent: SDTideEvent(time: now.addingTimeInterval(3600), event: .max, andHeight: 4.6),
            stationName: "La Jolla",
            tide: tide()
        )
    }

    private func makeEntries() -> [TideEntry] {
        let tide = tide()
        let short = shortName(for: stationName)
        let entries = (tide.allIntervals ?? []).map { interval -> TideEntry in
            TideEntry(
                date: interval.time.intervalStartDate(),
                units: units,
                height: interval.height,
                direction: tide.tideDirection(forTime: interval.time.timeInMinutesSinceMidnight()),
                nextEvent: try? tide.nextTide(from: interval.time),
                stationName: short,
                tide: tide
            )
        }
        return entries.isEmpty ? [placeholderEntry()] : entries
    }

    func placeholder(in context: Context) -> TideEntry {
        placeholderEntry()
    }

    func getSnapshot(in context: Context, completion: @escaping (TideEntry) -> Void) {
        completion(makeEntries().first ?? placeholderEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TideEntry>) -> Void) {
        let entries = makeEntries()
        completion(Timeline(entries: entries, policy: .after(Date.now.endOfDay())))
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

// MARK: - Views

struct WatchTideComplicationEntryView: View {
    var entry: Provider.Entry

    @Environment(\.widgetFamily) private var family

    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter
    }()

    private var heightText: String {
        String.tideFormatString(value: entry.height, units: entry.units)
    }

    private var arrowSymbol: String {
        entry.direction == .falling ? String.DownSymbol : String.UpSymbol
    }

    /// "1.65ft ▼ → 3.71ft in 2h", matching the old header text provider.
    private var headerText: String {
        var text = "\(heightText) \(arrowSymbol)"
        if let event = entry.nextEvent, let eventTime = event.eventTime {
            let nextHeight = String.tideFormatStringSmall(value: event.eventHeight, units: entry.units)
            let relative = Self.relativeFormatter.localizedString(for: eventTime, relativeTo: entry.date)
            text += " → \(nextHeight) \(relative)"
        }
        return text
    }

    var body: some View {
        switch family {
        case .accessoryCircular:
            circular
        case .accessoryRectangular:
            rectangular
        case .accessoryInline:
            Text("\(heightText) \(arrowSymbol)")
        case .accessoryCorner:
            corner
        default:
            rectangular
        }
    }

    private var circular: some View {
        TideGraph(tide: entry.tide, date: entry.date)
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(headerText)
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            TideGraph(tide: entry.tide, date: entry.date)
        }
    }

    private var corner: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Text(arrowSymbol)
                    .font(.caption2)
                Text(heightText)
                    .font(.system(size: 12, weight: .semibold))
                    .minimumScaleFactor(0.5)
            }
        }
        .widgetLabel(entry.stationName)
    }
}

// MARK: - Widget

struct WatchTideComplication: Widget {
    let kind = "WatchTideComplication"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            WatchTideComplicationEntryView(entry: entry)
        }
        .configurationDisplayName("Tide")
        .description("Current tide height, next event and the day's tide graph.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}
