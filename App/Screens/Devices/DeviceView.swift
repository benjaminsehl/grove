import SwiftUI

/// One device: what it is called, where it is, and what to do when it doesn't answer.
struct DeviceView: View {
    let id: HomeDevice.ID
    @Environment(Devices.self) private var devices
    @Environment(HouseStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isNaming: Bool
    @State private var name = ""
    @State private var setup: OpenSetup?
    @State private var isTrying = false
    @State private var isRemoving = false

    private struct OpenSetup: Identifiable {
        let id: String
        let start: SetupStart
    }

    var body: some View {
        Form {
            if let device = devices.list.devices.first(where: { $0.id == id }) {
                Group { sections(device) }.listRowBackground(Color.card)
            }
        }
        .pageBackdrop()
        .navigationBarTitleDisplayMode(.inline)
        .task { await store.history.load() }
        .sheet(item: $setup) { open in
            NavigationStack { SetupView(start: open.start, title: name) { setup = nil } }
        }
    }

    @ViewBuilder
    private func sections(_ device: HomeDevice) -> some View {
        Section { header(device) }.listRowBackground(Color.clear)
        Section {
            LabeledContent("Name") {
                TextField("Name", text: $name)
                    .multilineTextAlignment(.trailing)
                    .submitLabel(.done)
                    .focused($isNaming)
            }
            RoomPicker(room: room(of: device))
            if let camera = device.camera { RecordingPicker(camera: camera) }
            ForEach(device.links) { link in
                Button { setup = OpenSetup(id: link.id, start: link.start) } label: {
                    LabeledContent("Connection", value: link.name)
                }
                .tint(.primary)
            }
        } footer: {
            if let problem = devices.problem { Text(problem).foregroundStyle(.red) }
        }
        .onChange(of: device.name, initial: true) { name = device.name }
        .onChange(of: isNaming) { if !isNaming { rename(device) } }
        Section {
            fix(device)
            if device.canRemove { removal(of: device) }
        }
    }

    private func header(_ device: HomeDevice) -> some View {
        VStack(spacing: 12) {
            Image(systemName: device.kind.symbol).font(.system(size: 44)).foregroundStyle(.secondary).accessibilityHidden(true)
            if let trouble = device.trouble { Text(trouble.text).foregroundStyle(.ember) }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func fix(_ device: HomeDevice) -> some View {
        if case .signIn(let id) = device.trouble {
            Button("Sign in") { setup = OpenSetup(id: id, start: .waiting(id)) }
        } else if device.trouble == .offline, device.canRetry {
            Button("Try again") { Task { await retry(device) } }.disabled(isTrying)
        }
    }

    private func removal(of device: HomeDevice) -> some View {
        Button("Remove", role: .destructive) { isRemoving = true }
            .confirmationDialog("Remove \(device.name)?", isPresented: $isRemoving, titleVisibility: .visible) {
                Button("Remove", role: .destructive) { Task { await remove(device) } }
            }
    }

    private func room(of device: HomeDevice) -> Binding<DeviceRoom.ID?> {
        Binding { device.room } set: { room in
            if let room { Task { await devices.move(device, to: room) } }
        }
    }

    private func remove(_ device: HomeDevice) async {
        if await devices.remove(device) { dismiss() }
    }

    private func rename(_ device: HomeDevice) {
        let new = name.trimmingCharacters(in: .whitespacesAndNewlines)
        name = new.isEmpty ? device.name : new
        Task { await devices.rename(device, to: name) }
    }

    /// Home Assistant answers before the device has.
    private func retry(_ device: HomeDevice) async {
        isTrying = true
        defer { isTrying = false }
        await devices.retry(device)
        guard devices.problem == nil, (try? await Task.sleep(for: .seconds(3))) != nil else { return }
        await devices.load()
    }
}

#Preview {
    NavigationStack { DeviceView(id: "bedroom.right") }
        .modifier(DemoPreview())
}
