import SwiftUI

/// The connection, or how the house is when that is fine.
struct StatusLine: View {
    let house: House
    /// Also says how warm the house is, and that its doors are locked. An unlocked door is news, not a detail.
    var showsHouse = false
    var font = Font.subheadline.weight(.medium)
    @Environment(HouseStore.self) private var store
    @Environment(Session.self) private var session

    var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(.secondary)
    }

    private var text: String {
        switch store.status {
        case .connecting: "Connecting, showing the last known state"
        case .offline: "Can’t reach Home Assistant, trying again"
        case .refused: "Home Assistant refused the token"
        case .live: session.server == nil ? "Demo house, \(summary)" : summary.capitalizedFirst
        }
    }

    private var summary: String {
        let temperature = showsHouse ? house.temperature.map { "\($0.degrees) inside" } : nil
        return [litRooms, temperature, showsHouse && isLocked ? "locked" : nil].compactMap(\.self).joined(separator: ", ")
    }

    private var isLocked: Bool {
        !house.doors.isEmpty && house.doors.allSatisfy { !$0.needsYou && !store.isPending($0.id) }
    }

    private var litRooms: String {
        switch house.rooms.count(where: \.isLit) {
        case 0: "all dark"
        case 1: "1 room lit"
        case let count: "\(count) rooms lit"
        }
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
