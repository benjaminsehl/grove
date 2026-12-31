import Charts
import SwiftUI

/// A line through what was measured, then a dotted one through what is expected, over the steps that the plan asks for.
/// Bars along the bottom are when the heat runs. Touch it to read the temperature at any time.
struct TemperatureGraph: View {
    static let height: CGFloat = 160

    let day: TemperatureDay
    let span: ClosedRange<Date>
    /// Empty when nothing is planned.
    var steps: [HeatingPlan.Step] = []
    var weather: DayWeather?
    var outlook: HeatingOutlook?
    var heat: [DateInterval] = []
    @State private var touched: Date?

    /// A temperature at a time, whether it was measured or is expected.
    private struct Spot {
        let time: Date
        let degrees: Double
    }

    /// One end of a planned stretch.
    private struct Planned: Identifiable {
        let id: Int
        let time: Date
        let degrees: Double
        /// Counts up after each stretch that is off, so that a line isn't drawn across it.
        let run: Int
    }

    var body: some View {
        let chosen = touched.flatMap(spot)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(chosen?.time.formatted(date: .omitted, time: .shortened) ?? (outlook == nil ? "Today" : "Forecast"))
                    .font(.body.weight(.semibold))
                Spacer()
                Text(chosen?.degrees.degrees ?? summary).font(.subheadline).foregroundStyle(.secondary)
            }
            .monospacedDigit()
            if day.points.isEmpty && steps.isEmpty {
                Text("Nothing measured yet today.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: Self.height)
            } else {
                chart(chosen)
            }
        }
    }

    private func chart(_ chosen: Spot?) -> some View {
        let planned = self.planned
        let scale = day.scale(with: planned.map(\.degrees) + expected.map(\.degrees))
        return Chart {
            plan(planned)
            heating(from: scale.lowerBound, height: (scale.upperBound - scale.lowerBound) * 0.04)
            measured(above: scale.lowerBound)
            forecast
            if let chosen {
                RuleMark(x: .value("Time", chosen.time)).foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1))
            }
            if let marked = chosen ?? day.points.last.map({ Spot(time: $0.time, degrees: $0.degrees) }) {
                PointMark(x: .value("Time", marked.time), y: .value("Temperature", marked.degrees))
                    .foregroundStyle(.primary)
                    .symbolSize(90)
            }
        }
        .chartXScale(domain: span)
        .chartYScale(domain: scale)
        .chartXAxis {
            AxisMarks(values: hours) { _ in
                // The label stands beside its hour, not under it.
                AxisGridLine().foregroundStyle(.primary.opacity(0.08))
                AxisValueLabel(format: .dateTime.hour())
            }
        }
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { value in
                AxisGridLine().foregroundStyle(.primary.opacity(0.08))
                AxisValueLabel { if let degrees = value.as(Double.self) { Text(degrees.degrees) } }
            }
        }
        .chartXSelection(value: $touched)
        .frame(height: Self.height)
    }

    @ChartContentBuilder
    private func plan(_ planned: [Planned]) -> some ChartContent {
        ForEach(planned) { step in
            LineMark(
                x: .value("Time", step.time), y: .value("Planned", step.degrees),
                series: .value("Stretch", "Planned \(step.run)")
            )
            .foregroundStyle(.primary.opacity(0.35))
            .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
    }

    @ChartContentBuilder
    private func heating(from bottom: Double, height: Double) -> some ChartContent {
        ForEach(heat, id: \.start) { bar($0, from: bottom, height: height).foregroundStyle(.ember) }
        ForEach(coming, id: \.start) { bar($0, from: bottom, height: height).foregroundStyle(.ember.opacity(0.5)) }
    }

    private func bar(_ run: DateInterval, from bottom: Double, height: Double) -> some ChartContent {
        RectangleMark(
            xStart: .value("On", run.start), xEnd: .value("Off", run.end),
            yStart: .value("Bottom", bottom), yEnd: .value("Heat", bottom + height)
        )
    }

    @ChartContentBuilder
    private func measured(above bottom: Double) -> some ChartContent {
        ForEach(day.points, id: \.time) { point in
            AreaMark(
                x: .value("Time", point.time), yStart: .value("Bottom", bottom),
                yEnd: .value("Temperature", point.degrees), series: .value("Stretch", "Under \(point.stretch)")
            )
            .foregroundStyle(.linearGradient(colors: [.ember.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom))
            .interpolationMethod(.monotone)
            LineMark(
                x: .value("Time", point.time), y: .value("Temperature", point.degrees),
                series: .value("Stretch", "Measured \(point.stretch)")
            )
            .foregroundStyle(.ember)
            .interpolationMethod(.monotone)
            .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
        }
    }

    @ChartContentBuilder
    private var forecast: some ChartContent {
        ForEach(expected, id: \.time) { point in
            LineMark(
                x: .value("Time", point.time), y: .value("Temperature", point.degrees), series: .value("Stretch", "Expected")
            )
            .foregroundStyle(.ember)
            .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, dash: [0.5, 7]))
        }
    }

    private var expected: [HeatingOutlook.Point] { outlook?.points ?? [] }

    private var coming: [DateInterval] {
        [DateInterval](heating: expected.map { ($0.time, $0.isHeating) }, from: span.lowerBound, to: span.upperBound)
    }

    /// Midnight, 6 AM, noon and 6 PM.
    private var hours: [Date] {
        let midnight = Calendar.current.startOfDay(for: span.lowerBound)
        return [0, 1].compactMap { Calendar.current.date(byAdding: .day, value: $0, to: midnight) }
            .flatMap { day in [0, 6, 12, 18].map { Date(minuteOfDay: $0 * 60, on: day) } }
            .filter(span.contains)
    }

    private func spot(at time: Date) -> Spot? {
        if let last = expected.first, time > last.time {
            return outlook?.point(nearest: time).map { Spot(time: $0.time, degrees: $0.degrees) }
        }
        return day.point(nearest: time).map { Spot(time: $0.time, degrees: $0.degrees) }
    }

    private var planned: [Planned] {
        var planned: [Planned] = []
        var run = 0
        for step in steps {
            if let degrees = step.target.shown(on: weather) {
                planned.append(Planned(id: planned.count, time: step.time, degrees: degrees, run: run))
            } else {
                run += 1
            }
        }
        return planned
    }

    private var summary: String {
        let degrees = day.points.map(\.degrees) + expected.map(\.degrees)
        guard let low = degrees.min(), let high = degrees.max() else { return "" }
        return "\(low.degrees) to \(high.degrees)"
    }
}
