import Foundation

/// The house's alarm, which only a person turns on.
struct Alarm: Codable, Identifiable, Equatable, Sendable {
    enum State: Codable, Sendable {
        case off
        /// Turned on, with time to get out.
        case leaving
        case on
        /// Saw someone, and gives them time to turn it off.
        case noticed
        case sounding
        case unreachable
    }

    struct Sight: Codable, Equatable, Sendable {
        let room: String
        let time: Date
    }

    /// Lights that go on and off by themselves while the alarm is on, as if someone were home.
    struct Lights: Codable, Equatable, Sendable {
        let id: String
        var isOn: Bool
    }

    let id: String
    var state: State
    /// Nil in a house that can't do it.
    var lights: Lights?
    /// Where it noticed someone last.
    var room: String?
    /// The last person seen indoors, whether the alarm was on or not.
    var lastSeen: Sight?

    private static let recently: TimeInterval = 10 * 60

    func name(of id: String) -> String? {
        id == self.id ? "Alarm" : id == lights?.id ? "Alarm lights" : nil
    }

    var needsYou: Bool { state == .noticed || state == .sounding }

    /// Whom someone who turns it on may have forgotten.
    func maybeStillIn(at now: Date) -> Sight? {
        lastSeen.flatMap { now.timeIntervalSince($0.time) < Self.recently && !Self.waysOut.contains($0.room) ? $0 : nil }
    }
}

extension House {
    /// How long after Leave the alarm is offered beside the scenes.
    private static let farewell: TimeInterval = 5 * 60

    /// Whether the alarm belongs beside the scenes: while it is on, and just after someone ran Leave.
    func isAlarmNear(at now: Date) -> Bool {
        guard let alarm else { return false }
        switch alarm.state {
        case .leaving, .on, .noticed, .sounding: return true
        case .unreachable: return false
        case .off: return scene(for: .leave)?.lastRun.map { now.timeIntervalSince($0) < Self.farewell } ?? false
        }
    }
}
