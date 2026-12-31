import SwiftUI

/// A heater's day: how warm it was and will be, and the plan behind that.
struct HeaterDay: View {
    let climate: Climate
    var hasCard = false
    @Environment(HouseStore.self) private var store
    @State private var forecast = HeatingForecast()

    var body: some View {
        if hasCard { temperatures.padding(16).cardBackground() } else { temperatures.padding(.vertical, 8) }
        if let schedule = climate.schedule, let plan = schedule.plan {
            ScheduleCard(climate: climate, schedule: schedule, plan: plan, forecast: forecast)
        }
    }

    private var temperatures: some View {
        TemperatureToday(climate: climate, forecast: forecast)
            .task(id: store.status) {
                guard store.status == .live else { return }
                while !Task.isCancelled {
                    await forecast.load(climate, from: store)
                    try? await Task.sleep(for: .seconds(300))
                }
            }
    }
}
