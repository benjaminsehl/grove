import SwiftUI

/// Pauses or resumes a schedule that this app didn't write, so its times can't be shown.
struct ScheduleRow: View {
    let schedule: HeatingSchedule
    @Environment(HouseStore.self) private var store

    var body: some View {
        Toggle(isOn: Binding { schedule.isRunning } set: { store.setSchedule(schedule, isRunning: $0) }) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Home Assistant schedule")
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .sensoryFeedback(.selection, trigger: schedule.isRunning)
    }

    private var detail: String {
        schedule.isRunning
            ? "Changes the temperature through the day. Its times are in Home Assistant."
            : "Paused. Another app, such as Apple Home, may be setting the temperature."
    }
}
