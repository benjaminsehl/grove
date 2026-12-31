import SwiftUI

/// A week of naps. A tap on a day lists its naps, and a tap on one of those sets it right.
struct NapsView: View {
    let camera: Camera.ID
    @Environment(HouseStore.self) private var store
    @State private var log = NapLog()
    @State private var chosen: NapDay.ID?
    @State private var editing: Nap?
    /// The day that gets a nap which wasn't found.
    @State private var adding: NapDay?
    @ScaledMetric private var dayWidth = 40.0
    @ScaledMetric private var totalWidth = 80.0

    var body: some View {
        ScrollView {
            TimelineView(.everyMinute) { context in
                let week = NapDay.week(of: log, until: context.date)
                let day = week.first { $0.id == chosen } ?? week.first
                VStack(spacing: 12) {
                    days(week, chosen: day, at: context.date)
                    if let day, !day.naps.isEmpty { list(day.naps, at: context.date) }
                }
                .padding()
            }
        }
        .background(.backdrop)
        .navigationTitle("Naps")
        .sheet(item: $editing) { nap in
            NapEditor(camera: camera, nap: nap) { await load() }
        }
        .sheet(item: $adding) { day in
            NapEditor(camera: camera, day: day) { await load() }
        }
        .toolbar {
            Button("Add nap", systemImage: "plus") {
                let week = NapDay.week(of: log, until: .now)
                adding = week.first { $0.id == chosen } ?? week.first
            }
        }
        .task {
            while !Task.isCancelled {
                await load()
                try? await Task.sleep(for: .seconds(30))
            }
        }
    }

    private func load() async {
        if let latest = try? await store.history.naps(on: camera) { log = latest }
    }

    private func days(_ week: [NapDay], chosen day: NapDay?, at now: Date) -> some View {
        VStack(spacing: 0) {
            ForEach(week) { each in
                Button { chosen = each.id } label: {
                    HStack(spacing: 12) {
                        Text(each.time.start, format: .dateTime.weekday(.abbreviated))
                            .fontWeight(each.id == day?.id ? .semibold : .regular)
                            .frame(width: dayWidth, alignment: .leading)
                        NapStrip(day: each, now: now)
                        Text(each.naps.isEmpty ? "–" : each.total(at: now).napLength)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(width: totalWidth, alignment: .trailing)
                    }
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            if let first = week.first {
                NapHours(day: first).padding(.leading, dayWidth + 12).padding(.trailing, totalWidth + 12)
            }
        }
        .padding(16)
        .cardBackground()
    }

    private func list(_ naps: [Nap], at now: Date) -> some View {
        VStack(spacing: 0) {
            ForEach(naps) { nap in
                Button { editing = nap } label: {
                    HStack {
                        Text(nap.hours).fontWeight(.semibold)
                        Spacer()
                        Text(nap.length(at: now).napLength).foregroundStyle(.secondary).monospacedDigit()
                    }
                    .frame(minHeight: 56)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                if nap.id != naps.last?.id { Divider() }
            }
        }
        .padding(.horizontal, 16)
        .cardBackground()
    }
}
