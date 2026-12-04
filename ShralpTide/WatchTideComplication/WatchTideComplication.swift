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

/// Tide graph drawn so its alpha channel *is* the curve. Faces that tint
/// complications use the alpha as a mask, so an opaque background would paint
/// a solid block; a stroked line plus a translucent fill reads correctly both
/// on tinted faces and, at full strength, on colour faces.
private struct TideGraph: View {
    let tide: SDTide

    var body: some View {
        GeometryReader { geo in
            let points = normalizedPoints(in: geo.size)
            ZStack {
                filledArea(points, height: geo.size.height)
                    .fill(Color.primary.opacity(0.25))
                line(points)
                    .stroke(
                        Color.primary,
                        style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
                    )
            }
        }
        .accessibilityHidden(true)
    }

    private func normalizedPoints(in size: CGSize) -> [CGPoint] {
        let intervals = tide.allIntervals ?? []
        guard !intervals.isEmpty else { return [] }
        let heights = intervals.map { Double($0.height) }
        let low = heights.min() ?? 0
        let high = heights.max() ?? 1
        let span = max(high - low, 0.0001)
        let lastIndex = max(intervals.count - 1, 1)
        return intervals.enumerated().map { index, interval in
            CGPoint(
                x: size.width * CGFloat(index) / CGFloat(lastIndex),
                y: size.height * (1 - CGFloat((Double(interval.height) - low) / span))
            )
        }
    }

    private func line(_ points: [CGPoint]) -> Path {
        Path { path in
            guard let first = points.first else { return }
            path.move(to: first)
            for point in points.dropFirst() {
                path.addLine(to: point)
            }
        }
    }

    private func filledArea(_ points: [CGPoint], height: CGFloat) -> Path {
        Path { path in
            guard let first = points.first, let last = points.last else { return }
            path.move(to: CGPoint(x: first.x, y: height))
            path.addLine(to: first)
            for point in points.dropFirst() {
                path.addLine(to: point)
            }
            path.addLine(to: CGPoint(x: last.x, y: height))
            path.closeSubpath()
        }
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
        TideGraph(tide: entry.tide)
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(headerText)
                .font(.caption2)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            TideGraph(tide: entry.tide)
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
