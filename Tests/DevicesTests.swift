import Foundation
import Testing
@testable import Home

@MainActor
struct DevicesTests {
    private let devices = Devices(service: DemoDevices())

    @Test func `a camera is added with its code, then named and put in a room`() async throws {
        await devices.load()
        let found = try #require(devices.list.found.first)
        let progress = SetupProgress(.waiting(found.id), service: devices.service)
        await progress.begin()
        #expect(progress.step?.isHomeKitCode == true)
        await progress.send(try #require(HomeKitCode(text: "12345679")))
        let camera = try #require(await progress.added())
        await devices.setupEnded()
        await devices.rename(camera, to: "Study Camera")
        await devices.move(camera, to: "study")
        #expect(devices.list.found.isEmpty)
        #expect(devices.list.devices(in: "study").map(\.name) == ["Lamp", "Study Camera"])
        #expect(devices.changes == 3)
    }

    @Test func `what is fixed or removed no longer needs anyone`() async throws {
        await devices.load()
        for device in devices.list.needsYou {
            if device.trouble == .offline { await devices.retry(device) } else { #expect(await devices.remove(device)) }
        }
        #expect(devices.list.needsYou.isEmpty)
    }

    @Test func `the same name changes nothing`() async throws {
        await devices.load()
        let device = try #require(devices.list.devices.first)
        await devices.rename(device, to: device.name)
        await devices.rename(device, to: "")
        #expect(devices.changes == 0)
    }

    @Test func `adding a projector again is how its address changes`() async {
        let progress = SetupProgress(.addAgain(kind: "jvc_projector"), service: KnownDevice())
        await progress.begin()
        #expect(progress.step?.content == .done(entry: nil))
        let new = SetupProgress(.add(kind: "jvc_projector"), service: KnownDevice())
        await new.begin()
        #expect(new.step?.content == .known("Known"))
    }
}

/// Has every device already.
private struct KnownDevice: DeviceService {
    func begin(_ start: SetupStart) -> SetupStep { SetupStep(id: "f", kind: "jvc_projector", title: "", content: .known("Known")) }
    func answer(_ step: SetupStep, with values: [String: JSONValue]) -> SetupStep { step }
    func latest(of step: SetupStep) -> SetupStep { step }
    func cancel(_ step: SetupStep) {}
    func list() -> DeviceList { DeviceList() }
    func news() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
    func kinds() -> [DeviceKind] { [] }
    func devices(addedAs entry: String) -> [HomeDevice] { [] }
    func picture(of camera: String) throws -> Data { throw HomeAssistantError.notConnected }
    func rename(_ device: HomeDevice, to name: String) {}
    func move(_ device: HomeDevice, to room: DeviceRoom.ID) {}
    func retry(_ device: HomeDevice) {}
    func remove(_ device: HomeDevice) {}
    func hide(_ found: FoundDevice) {}
}
