import SwiftUI

/// The main thermostat with its day, then heated floors, then baseboards.
struct ClimateView: View {
    @Environment(HouseStore.self) private var store

    var body: some View {
        TabStack {
            ScrollView {
                Columns {
                    ForEach(devices(.thermostat), content: thermostat)
                } trailing: {
                    section("Floor heat", .floor)
                    section("Baseboards", .baseboard)
                }
                .padding()
            }
            .pageGlow(glow)
            .navigationTitle("Climate")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    ForEach(devices(.thermostat)) { ModeMenu(climate: $0) }
                }
            }
            .navigationDestination(for: HomePage.self) { $0.screen }
            .overlay {
                if store.house?.climate.isEmpty ?? true {
                    ContentUnavailableView("No heating or cooling", systemImage: "thermometer.medium")
                }
            }
        }
    }

    /// Warm while it heats, cool while it cools, and faint the rest of the time.
    private var glow: Color {
        switch devices(.thermostat).first?.activity {
        case .heating: .glow
        case .cooling: .window
        case nil: .glow.opacity(0.35)
        }
    }

    @ViewBuilder
    private func thermostat(_ climate: Climate) -> some View {
        ClimateHeader(climate: climate)
        HeaterDay(climate: climate)
        if climate.schedule?.plan == nil, climate.schedule?.isRunning != true {
            // One that runs but can't be read isn't this app's, and is in Settings.
            Text("No schedule in Grove")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .cardBackground()
        }
    }

    @ViewBuilder
    private func section(_ title: String, _ kind: Climate.Kind) -> some View {
        let devices = devices(kind)
        if !devices.isEmpty {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary).padding(.top, 8)
            VStack(spacing: 0) {
                ForEach(devices) { climate in
                    PlannedHeaterRow(climate: climate)
                    if climate.id != devices.last?.id { Divider() }
                }
            }
            .padding(.horizontal, 16)
            .cardBackground()
        }
    }

    private func devices(_ kind: Climate.Kind) -> [Climate] {
        store.house?.climate.filter { $0.kind == kind } ?? []
    }
}

#Preview {
    ClimateView()
        .modifier(DemoPreview())
}
