import SwiftUI

/// The room that is picked, or else the floor in view. A tap opens the room, or a list of the floor's rooms.
struct HouseTitle: View {
    let floor: Floor
    let room: Room?
    let open: (WatchPage) -> Void
    @Environment(HouseStore.self) private var store

    var body: some View {
        Button { open(room.map { .room($0.id) } ?? .rooms(floor.id)) } label: {
            VStack(alignment: .leading, spacing: 0) {
                Text(room?.name ?? floor.name).font(.footnote.weight(.semibold))
                Text(status)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(isLit ? AnyShapeStyle(.glow) : AnyShapeStyle(.secondary))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .shadow(color: .black, radius: 4)
            .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint(room == nil ? "Lists the rooms" : "Opens the room")
    }

    private var litRooms: Int { floor.rooms.count(where: \.isLit) }
    private var isLit: Bool { store.status == .live && (room?.isLit ?? (litRooms > 0)) }

    private var status: String {
        switch store.status {
        case .connecting: "Connecting…"
        case .offline: "Can’t reach it"
        case .refused: "Check your iPhone"
        case .live: room?.status ?? (litRooms == 0 ? "All dark" : "\(litRooms) lit")
        }
    }
}
