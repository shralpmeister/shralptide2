//
//  TideSnippetView.swift
//  ShralpTide
//
//  Structured Shortcuts value and Siri/Shortcuts snippet for the tide.
//

import AppIntents
import SwiftUI

struct TideReportEntity: TransientAppEntity {
    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Tide Report")

    var station: String = ""
    var height: Double = 0
    var units: String = ""
    var rising: Bool = true
    var nextEventType: String = ""
    var nextEventHeight: Double = 0
    var nextEventTime: Date = Date()
    var remaining: String = ""
    var heightText: String = ""
    var nextText: String = ""

    init() {}

    init(report: TideReport) {
        station = report.station
        height = Double(report.height)
        units = report.shortUnit
        rising = report.rising
        nextEventType = report.nextEvent?.type ?? ""
        nextEventHeight = Double(report.nextEvent?.height ?? 0)
        nextEventTime = report.nextEvent?.time ?? report.date
        remaining = report.remainingText
        heightText = report.heightText
        nextText = report.nextEventSummary
    }

    var displayRepresentation: DisplayRepresentation {
        let direction = rising ? "▲" : "▼"
        if nextText.isEmpty {
            return DisplayRepresentation(
                title: "\(station)",
                subtitle: "\(heightText) \(direction)"
            )
        }
        return DisplayRepresentation(
            title: "\(station)",
            subtitle: "\(heightText) \(direction) · \(nextText)"
        )
    }
}

struct TideSnippetView: View {
    let report: TideReport

    var body: some View {
        Group {
            if report.unavailable {
                Text(report.text)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    header
                    readout
                    if let chart = report.chart {
                        TideSnippetChart(chart: chart)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(report.station)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
            Spacer(minLength: 8)
            Text("Tide report")
                .font(.caption2)
                .textCase(.uppercase)
                .foregroundStyle(.secondary)
        }
    }

    private var readout: some View {
        HStack(alignment: .top, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(report.valueText)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(report.shortUnit)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(report.arrowSymbol)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.blue)
            }

            Spacer(minLength: 8)

            if let next = report.nextEvent {
                VStack(alignment: .trailing, spacing: 1) {
                    Text("Next \(next.type) \(report.nextHeightText)")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("in \(report.remainingText) · \(report.nextEventTimeText)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
        }
    }
}

private struct TideSnippetChart: View {
    let chart: TideChartData

    private let lineColor = Color.blue

    var body: some View {
        VStack(spacing: 1) {
            GeometryReader { proxy in
                let size = proxy.size
                ZStack(alignment: .topLeading) {
                    path(in: size, closed: true)
                        .fill(
                            LinearGradient(
                                colors: [lineColor.opacity(0.25), lineColor.opacity(0)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    path(in: size, closed: false)
                        .stroke(
                            lineColor,
                            style: StrokeStyle(
                                lineWidth: 2.5,
                                lineCap: .round,
                                lineJoin: .round
                            )
                        )
                    nowMarker(in: size)
                }
            }
            .frame(height: 62)

            HStack {
                Text(chart.startText)
                Spacer()
                Text(chart.endText)
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
    }

    private func point(_ point: TideChartPoint, in size: CGSize) -> CGPoint {
        CGPoint(
            x: point.x * size.width,
            y: (1 - point.y) * size.height
        )
    }

    private func path(in size: CGSize, closed: Bool) -> Path {
        Path { path in
            guard let first = chart.points.first else { return }
            path.move(to: point(first, in: size))
            for chartPoint in chart.points.dropFirst() {
                path.addLine(to: point(chartPoint, in: size))
            }
            if closed {
                path.addLine(to: CGPoint(x: size.width, y: size.height))
                path.addLine(to: CGPoint(x: 0, y: size.height))
                path.closeSubpath()
            }
        }
    }

    private func nowMarker(in size: CGSize) -> some View {
        let x = chart.nowX * size.width
        let y = (1 - chart.nowY) * size.height

        return ZStack(alignment: .topLeading) {
            Path { path in
                path.move(to: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: x, y: size.height))
            }
            .stroke(
                Color.secondary.opacity(0.5),
                style: StrokeStyle(lineWidth: 1, dash: [2, 3])
            )

            Circle()
                .fill(lineColor)
                .frame(width: 7, height: 7)
                .position(x: x, y: y)

            Text("now")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .position(
                    x: min(max(x + 16, 16), max(size.width - 16, 16)),
                    y: max(y - 10, 6)
                )
        }
    }
}
