import SwiftUI

/// A room as it looks, as bright as its lights. The Crown dims them together.
struct RoomPage: View {
    let id: Room.ID
    @Environment(HouseStore.self) private var store

    var body: some View {
        if let house = store.house {
            // A room with nothing to control still has its picture.
            let room = house.room(id) ?? Room(named: id)
            level(of: room)
                .corners { buttons(room, in: house) }
                .containerBackground(for: .navigation) { RoomBackdrop(room: room) }
                .sensoryFeedback(.selection, trigger: room.isLit)
        }
    }

    @ViewBuilder
    private func level(of room: Room) -> some View {
        if room.dimmers.isEmpty {
            value(room.lights.isEmpty ? "" : room.status, in: room)
        } else {
            LightCrown(lights: room.lights, level: room.brightness) { value($0 > 0 ? $0.percent : "Off", in: room) }
        }
    }

    @ViewBuilder
    private func buttons(_ room: Room, in house: House) -> some View {
        if !room.lights.isEmpty {
            CornerButton(name: "\(room.name) lights", symbol: "power", isOn: room.isLit) { store.toggle(room) }
                .disabled(room.reachableLights.isEmpty)
        }
        Spacer()
        if hasMore(room, in: house) {
            CornerLink(name: "Everything in the room", symbol: "list.bullet", page: .devices(id))
        }
    }

    private func value(_ text: String, in room: Room) -> some View {
        BigValue(text: text, detail: room.name)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }

    private func hasMore(_ room: Room, in house: House) -> Bool {
        room.lights.count > 1 || !room.fans.isEmpty || !room.scenes.isEmpty || !house.climate(in: room).isEmpty
    }
}

/// The room's picture, darker when its lights are low. Black for a room without one.
private struct RoomBackdrop: View {
    let room: Room

    var body: some View {
        let light = room.lights.isEmpty ? 0.7 : room.isLit ? 0.4 + 0.5 * room.brightness.squareRoot() : 0.18
        Color.black
            .overlay {
                if let picture { Image(uiImage: picture).resizable().scaledToFill().opacity(light) }
            }
            // Keeps the words readable on a white wall.
            .overlay { LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .center, endPoint: .bottom) }
            .clipped()
            .animation(.smooth, value: light)
    }

    private var picture: UIImage? {
        UIImage(contentsOfFile: Bundle.main.bundleURL.appending(path: "Rooms/\(room.name.fileName).jpg").path)
    }
}

#Preview {
    NavigationStack { RoomPage(id: "kitchen") }.modifier(DemoPreview())
}
