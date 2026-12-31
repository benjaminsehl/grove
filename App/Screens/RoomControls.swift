import SwiftUI

/// Everything a room can do: its lights all together, the naps of the child who sleeps here, and then each thing in it.
struct RoomControls: View {
    enum Part {
        case first, others, all
    }

    let room: Room
    var part = Part.all
    @Environment(HouseStore.self) private var store

    var body: some View {
        let features = store.house?.features(of: room, includesAll: true) ?? []
        VStack(spacing: DrawerSize.gap) {
            if part != .others {
                if !room.lights.isEmpty {
                    lights
                } else if let first = features.first {
                    RoomFeatureRow(feature: first)
                }
            }
            if part != .first {
                ForEach(sleepers) { NapsCard(camera: $0.id) }
                ForEach(features.dropFirst(room.lights.isEmpty ? 1 : 0)) { RoomFeatureRow(feature: $0) }
            }
        }
        .task { if part != .first, !cameras.isEmpty { await store.history.load() } }
    }

    @ViewBuilder
    private var lights: some View {
        if room.lights.count == 1, let light = room.lights.first {
            LightTile(light: light)
        } else {
            LightBar(name: "All lights", spokenName: "All lights", lights: room.lights, status: room.status) { store.toggle(room) }
        }
    }

    private var cameras: [Camera] { store.house?.cameras.filter { $0.room == room.id } ?? [] }
    private var sleepers: [Camera] { cameras.filter { store.history.recordings.sleepers.contains($0.id) } }
}
