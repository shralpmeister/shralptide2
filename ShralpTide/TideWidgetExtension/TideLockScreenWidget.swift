//
//  TideLockScreenWidget.swift
//  TideWidgetExtension
//
//  Lock Screen widget backed by the compact TideGlanceSnapshot written by the
//  app. The provider never runs the tide engine and never renders a chart.
//

import SwiftUI
import WidgetKit
import OSLog
#if os(watchOS)
import WatchTideFramework
#else
import ShralpTideFramework
#endif

struct TideGlanceEntry: TimelineEntry {
    let date: Date
    let stationName: String
    let shortStationName: String
    let units: String
    let height: Float
    let rising: Bool
    let tideFraction: Double
    let previousEvent: TideGlanceEvent?
    let nextEvent: TideGlanceEvent?
    let lowEvent: TideGlanceEvent?
    let highEvent: TideGlanceEvent?

    init(
        snapshot: TideGlanceSnapshot,
        datum: TideGlanceDatum,
        date: Date? = nil
    ) {
        self.date = date ?? datum.date
        stationName = snapshot.stationName
        shortStationName = snapshot.shortStationName
        units = snapshot.units
        height = datum.height
        rising = datum.rising
        tideFraction = datum.tideFraction
        previousEvent = datum.previousEvent
        nextEvent = datum.nextEvent
        lowEvent = datum.lowEvent
        highEvent = datum.highEvent
    }

    static var placeholder: TideGlanceEntry {
        let now = Date()
        return TideGlanceEntry(
            snapshot: TideGlanceSnapshot(
                version: TideGlanceSnapshot.schemaVersion,
                generatedAt: now,
                stationName: "La Jolla",
                shortStationName: "La Jolla",
                units: "US",
                entries: []
            ),
            datum: TideGlanceDatum(
                date: now,
                height: 3.26,
                rising: true,
                tideFraction: 0.6,
                previousEvent: TideGlanceEvent(
                    height: 0.4,
                    type: "low",
                    time: now.addingTimeInterval(-3 * 3600)
                ),
                nextEvent: TideGlanceEvent(
                    height: 4.6,
                    type: "high",
                    time: now.addingTimeInterval(3600)
                ),
                lowEvent: TideGlanceEvent(
                    height: 0.4,
                    type: "low",
                    time: now.addingTimeInterval(7 * 3600)
                ),
                highEvent: TideGlanceEvent(
                    height: 4.6,
                    type: "high",
                    time: now.addingTimeInterval(3600)
                )
            )
        )
    }
}

extension TideGlanceEntry {
    var unitsPref: SDTideUnitsPref {
        units == "metric" ? .METRIC : .US
    }

    var heightText: String {
        String.tideFormatStringSmall(value: height, units: unitsPref)
    }

    /// The gauge keeps the number large and the unit small so the readout
    /// never has to wrap inside the circle.
    var valueText: String {
        String.tideRoundedValue(value: height)
    }

    var unitText: String {
        unitsPref == .METRIC ? "m" : "ft"
    }

    var arrowSymbol: String {
        rising ? String.UpSymbol : String.DownSymbol
    }

    func eventValueText(_ event: TideGlanceEvent?) -> String {
        guard let event else { return "–" }
        return String.tideRoundedValue(value: event.height)
    }

    var nextEventText: String {
        guard let event = nextEvent else {
            return "No upcoming tide"
        }
        let eventHeight = String.tideFormatStringSmall(value: event.height, units: unitsPref)
        let time = DateFormatter.localizedString(
            from: event.time,
            dateStyle: .none,
            timeStyle: .short
        )
        return "\(eventHeight) \(event.type) at \(time)"
    }

    var accessibilityDescription: String {
        let direction = rising ? "rising" : "falling"
        guard nextEvent != nil else {
            return "Tide \(heightText), \(direction)"
        }
        return "Tide \(heightText), \(direction), next \(nextEventText)"
    }
}

struct TideGlanceProvider: TimelineProvider {
    private let log = Logger(subsystem: "com.shralpsoftware.ShralpTide2", category: "TideLockScreenWidget")

    func placeholder(in context: Context) -> TideGlanceEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (TideGlanceEntry) -> Void) {
        completion(entryForNow() ?? .placeholder)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TideGlanceEntry>) -> Void) {
        guard let snapshot = TideGlanceSnapshot.load(), !snapshot.entries.isEmpty else {
            log.info("No tide glance snapshot; showing placeholder")
            completion(
                Timeline(
                    entries: [.placeholder],
                    policy: .after(Date().addingTimeInterval(15 * 60))
                )
            )
            return
        }

        let now = Date()
        let allEntries = snapshot.entries.map { TideGlanceEntry(snapshot: snapshot, datum: $0) }
        let future = allEntries.filter { $0.date >= now.addingTimeInterval(-60) }

        let entries: [TideGlanceEntry]
        if future.isEmpty, let last = allEntries.last {
            // Keep the last known reading visible rather than an empty widget.
            entries = [
                TideGlanceEntry(
                    snapshot: snapshot,
                    datum: snapshot.entries.last!,
                    date: now
                )
            ]
            log.info("Snapshot has no future entries; showing last reading at \(last.date)")
        } else {
            entries = future
            log.info("Timeline with \(entries.count) entries from snapshot generated \(snapshot.generatedAt)")
        }

        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func entryForNow() -> TideGlanceEntry? {
        guard let snapshot = TideGlanceSnapshot.load(), !snapshot.entries.isEmpty else {
            return nil
        }
        let now = Date()
        if let entry = snapshot.entries.first(where: { $0.date >= now.addingTimeInterval(-60) }) {
            return TideGlanceEntry(snapshot: snapshot, datum: entry)
        }
        return TideGlanceEntry(snapshot: snapshot, datum: snapshot.entries.last!, date: now)
    }
}

struct TideLockScreenEntryView: View {
    let entry: TideGlanceEntry

    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryCircular:
            TideCircularGauge(entry: entry)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(entry.accessibilityDescription)
                .containerBackground(for: .widget) {
                    AccessoryWidgetBackground()
                }
        case .accessoryRectangular:
            rectangular
                .containerBackground(for: .widget) {
                    AccessoryWidgetBackground()
                }
        case .accessoryInline:
            Text("\(entry.heightText) \(entry.arrowSymbol) · \(entry.nextEventText)")
        default:
            rectangular
                .containerBackground(for: .widget) {
                    AccessoryWidgetBackground()
                }
        }
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(entry.shortStationName)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(entry.heightText)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .widgetAccentable()
                Text(entry.arrowSymbol)
                    .font(.system(size: 13, weight: .bold))
                    .widgetAccentable()
            }

            Text(entry.nextEventText)
                .font(.caption2)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Circular gauge: the direction sits in the middle with the current height
/// directly beneath it, and the previous/next high or low values sit at the
/// bottom ends of the arc. This uses the system's accessory circular gauge
/// style so the ring, marker, tint and rendering modes are all native.
struct TideCircularGauge: View {
    let entry: TideGlanceEntry

    @Environment(\.widgetRenderingMode) private var renderingMode

    private var accentColor: Color {
        renderingMode == .fullColor
            ? Color(red: 0, green: 1, blue: 1)
            : .primary
    }

    var body: some View {
        GeometryReader { proxy in
            let diameter = min(proxy.size.width, proxy.size.height)

            Gauge(value: entry.tideFraction, in: 0...1) {
                EmptyView()
            } currentValueLabel: {
                VStack(spacing: -2) {
                    Text(entry.arrowSymbol)
                        .font(
                            .system(
                                size: max(9, diameter * 0.20),
                                weight: .bold
                            )
                        )
                    Text(entry.heightText)
                        .font(
                            .system(
                                size: max(8, diameter * 0.22),
                                weight: .bold,
                                design: .rounded
                            )
                        )
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            } minimumValueLabel: {
                Text(entry.eventValueText(entry.lowEvent))
                    .font(
                        .system(
                            size: max(7, diameter * 0.10),
                            weight: .semibold,
                            design: .rounded
                        )
                    )
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            } maximumValueLabel: {
                Text(entry.eventValueText(entry.highEvent))
                    .font(
                        .system(
                            size: max(7, diameter * 0.10),
                            weight: .semibold,
                            design: .rounded
                        )
                    )
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .gaugeStyle(.accessoryCircular)
            .tint(accentColor)
            .frame(width: diameter, height: diameter)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

struct TideLockScreenWidget: Widget {
    let kind = TideGlanceSnapshot.widgetKind

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TideGlanceProvider()) { entry in
            TideLockScreenEntryView(entry: entry)
        }
        .configurationDisplayName("Tide Glance")
        .description("Current tide and the next event on the Lock Screen.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}
