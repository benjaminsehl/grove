import MatterSupport
import OSLog

/// Apple's own sheet for adding a Matter device. It scans the code, and asks for the name and the room.
enum MatterSheet {
    private static let log = Logger(subsystem: "Grove", category: "matter")

    static var isSupported: Bool { MatterAddDeviceRequest.isSupported }

    /// Returns whether something was added. The sheet itself says what went wrong.
    static func add() async -> Bool {
        do {
            try await MatterAddDeviceRequest(topology: MatterAddDeviceRequest.Topology(ecosystemName: "Grove", homes: [])).perform()
            return true
        } catch {
            log.info("Nothing added: \(error.localizedDescription)")
            return false
        }
    }
}
