//
//  WatchTideComplication.swift
//  WatchTideComplication
//
//  Watch-face complications backed by WidgetKit, replacing the ClockKit
//  ComplicationController. A timeline of upcoming tide entries provides the
//  equivalent of the old time-travel support.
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

    private func makeEntries() -> [TideEntry] {
        let tide = tide()
        let short = shortName(for: stationName)
        let entries = tide.allIntervals.map { interval -> TideEntry in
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

    func placeholder(in context: Context) -> TideEntry {
        placeholderEntry()
    }

    func getSnapshot(in context: Context, completion: @escaping (TideEntry) -> Void) {
        completion(makeEntries().first ?? placeholderEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TideEntry>) -> Void) {
        let entries = makeEntries()
        // Refresh at the end of the day, when the entries run out.
        let refresh = Date.now.endOfDay()
        completion(Timeline(entries: entries, policy: .after(refresh)))
    }
}

// MARK: - Sparkline

/// Compact tide curve, standing in for the ChartView/WatchChartView that the
/// ClockKit complication hosted.
struct TideSparkline: View {
    let tide: SDTide

    var body: some View {
        GeometryReader { geo in
            let intervals = tide.allIntervals ?? []
            let lastIndex = max(intervals.count - 1, 1)
            let heights = intervals.map { Double($0.height) }
            let low = heights.min() ?? 0
            let high = heights.max() ?? 1
            let span = max(high - low, 0.0001)

            Path { path in
                for (index, interval) in intervals.enumerated() {
                    let x = geo.size.width * CGFloat(index) / CGFloat(lastIndex)
                    let y = geo.size.height * (1 - CGFloat((Double(interval.height) - low) / span))
                    let point = CGPoint(x: x, y: y)
                    if index == 0 {
                        path.move(to: point)
                    } else {
                        path.addLine(to: point)
                    }
                }
            }
            .stroke(
                Color.primary,
                style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
            )
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Views

struct WatchTideComplicationEntryView: View {
    var entry: Provider.Entry

    @Environment(\.widgetFamily) private var family

    private var heightText: String {
        String.tideFormatString(value: entry.height, units: entry.units)
    }

    var body: some View {
        switch family {
        case .accessoryCircular:
            circular
        case .accessoryRectangular:
            rectangular
        case .accessoryInline:
            Text("\(entry.stationName) \(heightText)")
        case .accessoryCorner:
            corner
        default:
            rectangular
        }
    }

    private var directionSymbol: String {
        entry.direction == .rising ? "arrow.up" : "arrow.down"
    }

    private var circular: some View {
        ZStack(alignment: .bottom) {
            TideSparkline(tide: entry.tide)
                .padding(3)
            Text(heightText)
                .font(.system(size: 11, weight: .semibold))
                .minimumScaleFactor(0.5)
        }
        .widgetLabel {
            Text(entry.stationName)
        }
    }

    private var corner: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Image(systemName: directionSymbol)
                Text(heightText)
                    .font(.system(size: 12, weight: .semibold))
                    .minimumScaleFactor(0.5)
            }
        }
        .widgetLabel(entry.stationName)
    }

    private var rectangular: some View {
        HStack(spacing: 6) {
            TideSparkline(tide: entry.tide)
                .frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 3) {
                    Image(systemName: directionSymbol)
                    Text(heightText)
                        .font(.headline)
                }
                Text(entry.stationName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                if let event = entry.nextEvent {
                    Text("\(event.eventTypeDescription) \(event.eventTimeNativeFormat)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    /// 0...1 position of the current height between today's low and high.
    private var fractionFilled: Double {
        let low = Double(entry.tide.lowestTide.floatValue)
        let high = Double(entry.tide.highestTide.floatValue)
        guard high > low else { return 0.5 }
        return min(max((Double(entry.height) - low) / (high - low), 0), 1)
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
        .description("Current tide height and the next tide event.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}
