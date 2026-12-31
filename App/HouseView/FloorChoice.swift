import Foundation
import Observation

/// The floor someone looks at. It isn't saved, so the app opens on the main floor.
@MainActor
@Observable
final class FloorChoice {
    /// Nil until someone chooses one.
    var floor: Floor.ID?
    @ObservationIgnored private var left: Date?

    /// How long someone can be away and still find the floor they left.
    private static let pause: TimeInterval = 5 * 60

    func leave(at date: Date = .now) { left = date }

    /// iOS can keep the app open for days, so coming back later counts as opening it.
    func comeBack(at date: Date = .now) {
        if let left, date.timeIntervalSince(left) >= Self.pause { floor = nil }
        left = nil
    }
}
