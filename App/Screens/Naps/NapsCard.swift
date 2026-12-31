import SwiftUI

/// How long a child sleeps now or slept last, and today's naps. A tap opens the week.
struct NapsCard: View {
    let camera: Camera.ID
    @Environment(HouseStore.self) private var store
    @State private var log: NapLog?

    var body: some View {
        VStack {
            if let log {
                TimelineView(.everyMinute) { context in
                    NavigationLink(value: HomePage.naps(camera)) { card(log, at: context.date) }.buttonStyle(.plain)
                }
            }
        }
        .task {
            while !Task.isCancelled {
                if let latest = try? await store.history.naps(on: camera) { log = latest }
                try? await Task.sleep(for: .seconds(30))
            }
        }
    }

    private func card(_ log: NapLog, at now: Date) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if let last = log.naps.last {
                VStack(alignment: .leading, spacing: 2) {
                    Text(last.length(at: now).napLength).font(.system(size: 44, weight: .semibold))
                    Text(last.hours).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            if let today = NapDay.week(of: log, until: now).first {
                VStack(spacing: 6) {
                    NapStrip(day: today, now: now)
                    NapHours(day: today)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .contentShape(.rect)
        .cardBackground()
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the week")
    }
}
