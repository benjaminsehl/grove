import Foundation

/// Something worth a look that a camera saw. Plain motion isn't, because trees and shadows make too much of it.
struct CameraEvent: Identifiable, Equatable, Sendable {
    enum Kind: String, Codable, CaseIterable, Sendable {
        case person, vehicle, animal, package, ring
    }

    let id: String
    let camera: Camera.ID
    let kind: Kind
    let time: DateInterval
    /// Where in the picture it was, in order of time. Empty when nobody noted that.
    var path: [Sighting] = []

    /// A little early, to see where it came from.
    var lead: Date { time.start - 3 }
}

extension [CameraEvent] {
    /// Close enough to an event's start that the next step shouldn't lead to it again.
    private static var margin: TimeInterval { 5 }

    /// What is seen at a moment, or about to be.
    func event(at date: Date) -> CameraEvent? { last { $0.lead <= date && date <= $0.time.end } }

    /// The event to go back to. Some way into one, that is its own start.
    func previous(before date: Date) -> CameraEvent? { last { $0.time.start < date - Self.margin } }

    func next(after date: Date) -> CameraEvent? { first { $0.time.start > date + Self.margin } }
}
