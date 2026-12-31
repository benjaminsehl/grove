import SwiftUI

struct RoomRow: View {
    let room: Room
    @Environment(HouseStore.self) private var store

    var body: some View {
        HStack(spacing: 14) {
            NavigationLink(value: room.id) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(room.name).font(.body.weight(.semibold))
                    Text(summary).font(.footnote).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            if !room.lights.isEmpty { RoomToggle(room: room) }
        }
    }

    private var summary: String {
        let lit = room.lights.count(where: \.state.isOn)
        let offline = room.lights.count - room.reachableLights.count
        var parts = [store.house?.temperature(in: room)?.degrees].compactMap(\.self)
        if room.lights.isEmpty { return parts.first ?? "" }
        parts.append(lit == 0 ? "off" : lit == room.lights.count ? "on" : "\(lit) of \(room.lights.count) on")
        if offline > 0 { parts.append("\(offline) offline") }
        return parts.joined(separator: ", ").capitalizedFirst
    }
}
