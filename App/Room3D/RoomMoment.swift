import Foundation
import simd

/// Something going on in a room that its picture can show, such as a film on the screen.
struct RoomMoment: Decodable, Sendable {
    enum Kind: String, Decodable, Sendable {
        /// Someone watches a film or plays a game in the theatre.
        case film
        /// The table is set.
        case dinner
        /// A TV is on.
        case show
        /// A TV that is off shows a painting.
        case painting
        /// A shower steamed up the mirror.
        case steam
    }

    let name: Kind
    /// The file with the light it adds to the room, if it gives any.
    let glow: String?
    /// How wide that picture is, when it is smaller than the room's.
    let width: Int?
    /// How much it brightens the whole picture.
    let mean: Float
    /// The part of the picture that looks different: its left and top, then its width and height in pixels.
    let box: [Int]?
    /// What the lights of the room do in that part, one file for each of them.
    let layers: [String]?
    let screen: Screen?
    /// Which way to look to see it.
    let yaw: Float?

    /// Where a film shows.
    struct Screen: Decodable, Sendable {
        /// The yaw and pitch of each corner, clockwise from the top left.
        let corners: [SIMD2<Float>]
        /// How much light something white on it gives by itself. The glow is for a screen that gives this much.
        let light: Float
        /// What each light of the room adds to that: a painting is lit by the room, and a TV gets brighter in a bright one.
        let paper: [SIMD3<Float>]?
        /// The file with what it always shows.
        let picture: String?
    }
}

extension House {
    /// What the picture of a room should show, from what it can.
    func moment(in room: Room, of moments: [RoomMoment], at date: Date = .now) -> RoomMoment? {
        moments.first { isNow($0.name, in: room, at: date) }
    }

    private func isNow(_ kind: RoomMoment.Kind, in room: Room, at date: Date) -> Bool {
        switch kind {
        case .film, .show: player(for: kind, in: room) != nil
        case .dinner: isDinner(at: date) && room.lights.contains { $0.state.isOn }
        case .painting: screens(in: room).contains(where: \.isShowingArt)
        // The house turns the fan on by itself when the air gets damp.
        case .steam: room.fans.contains(where: \.isOn)
        }
    }

    /// What plays on the screen in a room.
    func player(for kind: RoomMoment.Kind, in room: Room) -> MediaPlayer? {
        switch kind {
        case .film: room.id == theatreRoom?.id ? filmOnScreen : nil
        case .show: screens(in: room).first(where: \.isOn)
        case .dinner, .painting, .steam: nil
        }
    }

    /// What the projector shows, once it is warm. A paused film stays on the screen.
    var filmOnScreen: MediaPlayer? {
        guard let projector, projector.state == .on, projector.change == nil, let watching,
              watching.state == .playing || watching.state == .paused else { return nil }
        return watching
    }

    /// From the scene for dinner until the next one, or for two hours.
    private func isDinner(at date: Date) -> Bool {
        let last = EverydayScene.allCases.compactMap { scene(for: $0) }.filter { $0.lastRun != nil }
            .max { ($0.lastRun ?? date) < ($1.lastRun ?? date) }
        guard let last, last.use == .dinner, let start = last.lastRun else { return false }
        return date.timeIntervalSince(start) < 2 * 3600
    }
}

extension RoomMoment.Screen {
    /// How much light something white on it gives, while the lights of the room are this bright.
    func white(in lights: [SIMD3<Float>]) -> SIMD3<Float> {
        zip(lights, paper ?? []).reduce(SIMD3(repeating: light)) { $0 + $1.0 * $1.1 }
    }

    /// Turns a direction from the eye into a place on the screen: across, down, and a third that both are divided by.
    /// The third is negative behind the eye. Nil when the corners aren't those of a flat screen.
    var places: [SIMD3<Float>]? {
        guard corners.count == 4 else { return nil }
        let rays = corners.map { RoomCamera(yaw: $0.x, pitch: $0.y).forward }
        // How far away the other corners are, when the first is 1 away: both diagonals have the same middle.
        let volume = dot(rays[1], cross(rays[3], -rays[2]))
        guard abs(volume) > 1e-6 else { return nil }
        let start = rays[0]
        let across = rays[1] * (dot(start, cross(rays[3], -rays[2])) / volume) - start
        let down = rays[3] * (dot(rays[1], cross(start, -rays[2])) / volume) - start
        let size = dot(across, cross(down, start))
        guard abs(size) > 1e-6 else { return nil }
        return [cross(down, start) / size, cross(start, across) / size, cross(across, down) / size]
    }
}
