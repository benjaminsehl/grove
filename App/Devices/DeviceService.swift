import Foundation

/// Where devices are managed: in Home Assistant, or in the built-in demo.
protocol DeviceService: Sendable {
    func list() async throws -> DeviceList
    /// Says so whenever something is found or stops waiting. Ends when that can't be followed.
    func news() -> AsyncStream<Void>
    /// Everything that can be added.
    func kinds() async throws -> [DeviceKind]
    /// The devices that a setup added. Waits a moment for them.
    func devices(addedAs entry: String) async throws -> [HomeDevice]
    func picture(of camera: String) async throws -> Data

    func begin(_ start: SetupStart) async throws -> SetupStep
    func answer(_ step: SetupStep, with values: [String: JSONValue]) async throws -> SetupStep
    /// Where the setup is now, for one that goes on by itself.
    func latest(of step: SetupStep) async throws -> SetupStep
    func cancel(_ step: SetupStep) async

    func rename(_ device: HomeDevice, to name: String) async throws
    func move(_ device: HomeDevice, to room: DeviceRoom.ID) async throws
    func retry(_ device: HomeDevice) async throws
    func remove(_ device: HomeDevice) async throws
    /// Stops offering something that was found.
    func hide(_ found: FoundDevice) async throws
}
