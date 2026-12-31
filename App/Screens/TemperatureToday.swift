import SwiftUI

/// How warm a heater has been, and what its plan asks for. When it can be told how warm it will be, that is shown too,
/// for the coming night and morning. Otherwise it shows today.
struct TemperatureToday: View {
    /// How much of the past to show in front of a forecast.
    private static let past: TimeInterval = 6 * 3600

    let climate: Climate
    let forecast: HeatingForecast
    /// A plan to try out instead of the heater's own.
    var draft: HeatingPlan?
    @Environment(HouseStore.self) private var store

    var body: some View {
        if let readings = forecast.readings {
            let now = Date.now
            let outlook = forecast.outlook(for: draft ?? climate.schedule?.plan, of: climate, in: store.house, at: now)
            let span = span(around: now, isForecast: outlook != nil)
            TemperatureGraph(
                day: day(readings, from: span.lowerBound, at: now), span: span,
                steps: plan?.steps(from: span.lowerBound, to: span.upperBound, weather: weather) ?? [],
                weather: weather, outlook: outlook, heat: outlook == nil ? [] : heat(readings, in: span, until: now)
            )
        } else {
            VStack(alignment: .leading, spacing: 12) {
                Text("Today").font(.body.weight(.semibold))
                Group {
                    if forecast.hasFailed || store.status == .offline || store.status == .refused {
                        Text("Today’s temperatures couldn’t be read.").foregroundStyle(.secondary)
                    } else {
                        ProgressView()
                    }
                }
                .frame(maxWidth: .infinity, minHeight: TemperatureGraph.height)
            }
        }
    }

    private var weather: DayWeather? { store.house?.outdoors?.day }

    /// A paused plan asks for nothing, so it isn't drawn.
    private var plan: HeatingPlan? {
        climate.schedule?.isRunning == true ? draft ?? climate.schedule?.plan : nil
    }

    private func span(around now: Date, isForecast: Bool) -> ClosedRange<Date> {
        guard !isForecast else { return now - Self.past...now + HeatingOutlook.length }
        let midnight = Calendar.current.startOfDay(for: now)
        return midnight...midnight + 24 * 3600
    }

    private func heat(_ readings: [TemperatureReading], in span: ClosedRange<Date>, until now: Date) -> [DateInterval] {
        [DateInterval](heating: readings.map { ($0.time, $0.isHeating) }, from: span.lowerBound, to: now)
    }

    /// The past, then what it measures now if that is known to be true.
    private func day(_ readings: [TemperatureReading], from start: Date, at now: Date) -> TemperatureDay {
        let isKnown = store.status == .live && climate.current != nil && !climate.isStale(at: now)
        let latest = isKnown ? [TemperatureReading(time: now, degrees: climate.current)] : []
        // Without news, the line stops where the news did.
        let end = climate.isStale(at: now) ? climate.reported ?? now : now
        return TemperatureDay(readings + latest, from: start, to: max(start, end))
    }
}
