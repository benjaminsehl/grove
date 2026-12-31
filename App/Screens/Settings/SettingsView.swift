import Scanner
import SwiftUI

/// How the house looks on the first screen, and the way to everything behind the app: the devices, this phone, the
/// connection and scanning.
struct SettingsView: View {
    @Environment(Session.self) private var session
    @Environment(HouseStore.self) private var store
    @Environment(Devices.self) private var devices
    @Environment(Presence.self) private var presence
    @Environment(\.dismiss) private var dismiss
    @State private var isScanning = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    AnglePicker()
                    SettingsCard {
                        devicesRow
                        if session.server != nil, Presence.isPossible { phoneRow }
                        serverRow
                    }
                    schedules
                    SettingsCard { scanRow }
                    WeatherCredit()
                }
                .buttonStyle(.plain)
                .padding()
            }
            .background(.backdrop)
            .fullScreenCover(isPresented: $isScanning) { ScanCover() }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close", systemImage: "xmark", action: dismiss.callAsFunction).tint(.primary)
                }
            }
            .task(id: session.server) { await devices.load() }
        }
    }

    private var devicesRow: some View {
        NavigationLink { DevicesView() } label: {
            let count = devices.list.found.count + devices.list.needsYou.count
            SettingsRow(symbol: "switch.2", name: "Devices", value: count > 0 ? count.formatted() : nil, needsYou: true)
        }
    }

    private var phoneRow: some View {
        NavigationLink { PhoneView() } label: {
            SettingsRow(symbol: "location", name: presence.title, value: presence.status ?? "Off", needsYou: presence.needsYou)
        }
    }

    private var serverRow: some View {
        NavigationLink { ServerView() } label: {
            let isConnected = session.server != nil
            SettingsRow(
                symbol: "wifi", name: "Home Assistant", value: isConnected ? store.status.name : "Connect",
                needsYou: !isConnected || store.status.needsYou
            )
        }
    }

    private var scanRow: some View {
        Button { isScanning = true } label: {
            SettingsRow(symbol: "camera.viewfinder", name: ScanCover.canScan ? "Scan your home" : "Photograph your home", opensPage: false)
        }
    }

    /// Schedules that this app didn't write. The others are on the Climate page.
    @ViewBuilder
    private var schedules: some View {
        let schedules = store.house?.climate.compactMap(\.schedule).filter { $0.plan == nil } ?? []
        if !schedules.isEmpty {
            SettingsCard {
                ForEach(schedules, id: \.id) { ScheduleRow(schedule: $0).padding(.vertical, 12) }
            }
        }
    }
}

#Preview {
    SettingsView()
        .modifier(DemoPreview())
}
