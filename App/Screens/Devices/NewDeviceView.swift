import SwiftUI

/// Names something that was just added and puts it in a room.
struct NewDeviceView: View {
    let device: HomeDevice
    let onEnd: () -> Void
    @Environment(Devices.self) private var devices
    @State private var name: String
    @State private var room: DeviceRoom.ID?
    @State private var picture: UIImage?
    @State private var isSaving = false

    init(device: HomeDevice, onEnd: @escaping () -> Void) {
        self.device = device
        self.onEnd = onEnd
        _name = State(initialValue: device.name)
        _room = State(initialValue: device.room)
    }

    var body: some View {
        Form {
            if let picture {
                Image(uiImage: picture)
                    .resizable()
                    .scaledToFit()
                    .listRowInsets(EdgeInsets())
                    .accessibilityHidden(true)
            }
            Section {
                LabeledContent("Name") { TextField("Name", text: $name).multilineTextAlignment(.trailing) }
                RoomPicker(room: $room)
            } footer: {
                if let problem = devices.problem { Text(problem).foregroundStyle(.red) }
            }
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { Task { await save() } }.disabled(isSaving)
            }
        }
        .onChange(of: room) { suggestName() }
        .task { await loadPicture() }
    }

    /// "Study Camera" says more than the model, unless someone typed a name.
    private func suggestName() {
        guard device.kind == .camera, let place = devices.list.rooms.first(where: { $0.id == room })?.name else { return }
        let suggestions = devices.list.rooms.map { "\($0.name) Camera" }
        if name == device.name || suggestions.contains(name) { name = "\(place) Camera" }
    }

    private func loadPicture() async {
        guard let camera = device.camera, let data = try? await devices.service.picture(of: camera) else { return }
        picture = UIImage(data: data)
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        await devices.rename(device, to: name.trimmingCharacters(in: .whitespacesAndNewlines))
        guard devices.problem == nil else { return }
        if let room { await devices.move(device, to: room) }
        if devices.problem == nil { onEnd() }
    }
}
