import Foundation

/// What the recorder has kept, and what it noticed.
struct Recordings: Equatable, Sendable {
    /// Since when each camera is recorded. A camera without recordings isn't here.
    var starts: [Camera.ID: Date] = [:]
    /// When the recordings of a camera that is only live now end.
    var ends: [Camera.ID: Date] = [:]
    /// How much of each camera is kept. A recorder that can't change that leaves it empty.
    var modes: [Camera.ID: RecordingMode] = [:]
    /// The cameras whose room a child sleeps in.
    var sleepers: Set<Camera.ID> = []
    /// Oldest first.
    var events: [CameraEvent] = []

    /// The first moment that any camera has.
    var start: Date? { starts.values.min() }

    /// The last moment that a camera has, or that any of them has.
    func end(of camera: Camera.ID?, at now: Date) -> Date {
        if let camera { return ends[camera] ?? now }
        return ends.count < starts.count ? now : ends.values.max() ?? now
    }

    func events(on camera: Camera.ID) -> [CameraEvent] {
        events.filter { $0.camera == camera }
    }
}
