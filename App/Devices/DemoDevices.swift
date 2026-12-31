import Foundation

/// Made-up devices for the demo house, with one waiting to be added.
actor DemoDevices: DeviceService {
    private static let camera = FoundDevice(id: "demo-camera", name: "Camera Hub", isCamera: true)
    private static let projector = DeviceKind(id: "jvc_projector", name: "JVC Projector")

    private var devices: [HomeDevice]
    private var found = [camera]
    private let rooms: [DeviceRoom]

    init(house: House = .demo) {
        let rooms = house.floors.flatMap(\.rooms)
        let offline = Set(house.offlineDevices.map(\.id))
        func device(_ id: String, _ name: String, _ kind: HomeDevice.Kind, in room: String) -> HomeDevice {
            HomeDevice(id: id, name: name, room: room, kind: kind, trouble: offline.contains(id) ? .offline : nil, canRetry: true, canRemove: true)
        }
        devices = rooms.flatMap { room in
            room.lights.map { device($0.id, $0.name, .light, in: room.id) } + room.fans.map { device($0.id, $0.name, .fan, in: room.id) }
        } + [
            HomeDevice(
                id: "projector", name: "Projector", room: "theatre", kind: .projector,
                links: [HomeDevice.Link(id: "projector", name: Self.projector.name, start: .addAgain(kind: Self.projector.id))],
                canRetry: true, canRemove: true
            ),
            HomeDevice(id: "porch.camera", name: "Porch Camera", room: "landing", kind: .camera, camera: "porch.camera", canRemove: true),
            HomeDevice(id: "sensor", name: "Door Sensor", room: "landing", kind: .sensor, trouble: .battery(9), canRemove: true),
        ]
        self.rooms = rooms.map { DeviceRoom(id: $0.id, name: $0.name) }.sorted { $0.name < $1.name }
    }

    func list() -> DeviceList {
        DeviceList(devices: devices.sorted { $0.name < $1.name }, found: found, rooms: rooms)
    }

    nonisolated func news() -> AsyncStream<Void> { AsyncStream { $0.finish() } }

    func kinds() -> [DeviceKind] {
        [
            DeviceKind(id: "hue", name: "Philips Hue", isUsed: true), DeviceKind(id: "sonos", name: "Sonos", isUsed: true),
            Self.projector, DeviceKind(id: "samsungtv", name: "Samsung Smart TV"),
        ]
    }

    func devices(addedAs entry: String) -> [HomeDevice] { devices.filter { $0.id == entry } }

    func picture(of camera: String) throws -> Data {
        guard let file = Bundle.main.url(forResource: "demo-backyard.camera", withExtension: "jpg") else { throw HomeAssistantError.notConnected }
        return try Data(contentsOf: file)
    }

    // MARK: Setups

    func begin(_ start: SetupStart) -> SetupStep {
        switch start {
        case .waiting:
            step(DeviceKind.homeKit, [SetupField(path: ["pairing_code"], name: "HomeKit code", kind: .text(isSecret: false))])
        case .add, .addAgain, .change:
            step(Self.projector, [
                SetupField(path: ["host"], name: "Address", kind: .text(isSecret: false)),
                SetupField(path: ["port"], name: "Port", kind: .number(isWhole: true), value: .number(20554)),
                SetupField(path: ["password"], name: "Password", kind: .text(isSecret: true), isRequired: false),
            ])
        }
    }

    /// Any code will do.
    func answer(_ step: SetupStep, with values: [String: JSONValue]) -> SetupStep {
        var step = step
        if step.isHomeKitCode, !found.isEmpty {
            found = []
            devices.append(HomeDevice(id: Self.camera.id, name: Self.camera.name, kind: .camera, camera: "demo", canRemove: true))
            step.content = .done(entry: Self.camera.id)
        } else {
            step.content = .done(entry: nil)
        }
        return step
    }

    func latest(of step: SetupStep) -> SetupStep { step }

    func cancel(_ step: SetupStep) {}

    private func step(_ kind: DeviceKind, _ fields: [SetupField]) -> SetupStep {
        SetupStep(id: kind.id, kind: kind.id, title: kind.name, content: .form(SetupStep.Form(name: "user", fields: fields)))
    }

    // MARK: Changes

    func rename(_ device: HomeDevice, to name: String) { change(device) { $0.name = name } }

    func move(_ device: HomeDevice, to room: DeviceRoom.ID) { change(device) { $0.room = room } }

    func retry(_ device: HomeDevice) { change(device) { $0.trouble = nil } }

    func remove(_ device: HomeDevice) { devices.removeAll { $0.id == device.id } }

    func hide(_ found: FoundDevice) { self.found.removeAll { $0.id == found.id } }

    private func change(_ device: HomeDevice, _ work: (inout HomeDevice) -> Void) {
        guard let index = devices.firstIndex(where: { $0.id == device.id }) else { return }
        work(&devices[index])
    }
}
