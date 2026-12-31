import SwiftUI

/// Everything in the house: what is new, what needs someone, and the rest by room.
struct DevicesView: View {
    @Environment(Devices.self) private var devices
    @State private var words = ""
    @State private var isAdding = false
    @State private var adding: FoundDevice?

    var body: some View {
        List {
            Group {
                if words.isEmpty {
                    if devices.isLoaded { sections }
                } else {
                    ForEach(devices.list.devices(named: words)) { DeviceLine(device: $0) }
                }
            }
            .listRowBackground(Color.card)
        }
        .pageBackdrop()
        .overlay { if !devices.isLoaded { waiting } }
        .searchable(text: $words)
        .navigationTitle("Devices")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Add", systemImage: "plus") { isAdding = true } }
        .refreshable { await devices.load() }
        .task { await devices.follow() }
        .sheet(isPresented: $isAdding) { KindsView() }
        .sheet(item: $adding) { found in
            NavigationStack { SetupView(start: .waiting(found.id), title: found.name) { adding = nil } }
        }
    }

    @ViewBuilder
    private var sections: some View {
        if let problem = devices.problem { Text(problem).foregroundStyle(.red) }
        if !devices.list.found.isEmpty {
            Section("New") { ForEach(devices.list.found, content: row) }
        }
        if !devices.list.needsYou.isEmpty {
            Section("Needs you") { ForEach(devices.list.needsYou) { DeviceLine(device: $0) } }
        }
        Section("Rooms") {
            ForEach(devices.list.usedRooms) { roomRow($0.id, $0.name) }
            if !devices.list.devices(in: nil).isEmpty { roomRow(nil, "No room") }
        }
    }

    private func row(_ found: FoundDevice) -> some View {
        HStack {
            Label {
                Text(found.name)
            } icon: {
                Image(systemName: (found.isCamera ? HomeDevice.Kind.camera : .other).symbol).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Add") { adding = found }.buttonStyle(.bordered)
        }
        .swipeActions {
            Button("Hide") { Task { await devices.hide(found) } }
        }
    }

    private func roomRow(_ room: DeviceRoom.ID?, _ name: String) -> some View {
        NavigationLink { DeviceRoomView(room: room, name: name) } label: {
            LabeledContent(name, value: devices.list.devices(in: room).count, format: .number)
        }
    }

    @ViewBuilder
    private var waiting: some View {
        if let problem = devices.problem {
            ContentUnavailableView(problem, systemImage: "wifi.slash")
        } else {
            ProgressView()
        }
    }
}

#Preview {
    NavigationStack { DevicesView() }
        .modifier(DemoPreview())
}
