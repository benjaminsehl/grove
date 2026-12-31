import MatterSupport
import OSLog

/// What Apple's setup sheet asks of Grove while it adds a Matter device.
final class MatterRequestHandler: MatterAddDeviceExtensionRequestHandler {
    private static let log = Logger(subsystem: "Grove", category: "matter")

    private let house = ServerKeychain().load().map(MatterHouse.init(server:))

    /// Home Assistant checks the device's certificate itself.
    override func validateDeviceCredential(_ deviceCredential: DeviceCredential) async throws {}

    override func selectWiFiNetwork(from wifiScanResults: [WiFiScanResult]) async throws -> WiFiNetworkAssociation {
        .defaultSystemNetwork
    }

    override func selectThreadNetwork(from threadScanResults: [ThreadScanResult]) async throws -> ThreadNetworkAssociation {
        .defaultSystemNetwork
    }

    override func commissionDevice(
        in home: MatterAddDeviceRequest.Home?, onboardingPayload: String, commissioningID: UUID
    ) async throws {
        guard let house else { throw HomeAssistantError.notConnected }
        do {
            try await house.add(onboardingPayload)
        } catch {
            Self.log.error("Couldn't add it: \(error.localizedDescription)")
            throw error
        }
    }

    override func rooms(in home: MatterAddDeviceRequest.Home?) async -> [MatterAddDeviceRequest.Room] {
        do {
            return try await house?.rooms().map { MatterAddDeviceRequest.Room(displayName: $0.name) } ?? []
        } catch {
            Self.log.error("Couldn't read the rooms: \(error.localizedDescription)")
            return []
        }
    }

    override func configureDevice(named name: String, in room: MatterAddDeviceRequest.Room?) async {
        do {
            try await house?.name(name, in: room?.displayName)
        } catch {
            Self.log.error("Couldn't name it: \(error.localizedDescription)")
        }
    }
}
