import SwiftUI

/// One floor of the house, as bright as its lights, with a line around the room that was picked.
/// A floor without a picture is a list of its rooms.
struct HouseFloor: View {
    let house: House
    let floor: Floor
    /// Whether this is the floor in view. The others take no taps, and VoiceOver skips them.
    let isShown: Bool
    let outlined: FloorScene.Space.ID?
    /// Gets the room that was tapped, or nil for a tap beside the house.
    let onTap: (FloorScene.Space.ID?) -> Void
    let onSwitch: (Room) -> Void
    let onOpen: (Room) -> Void
    @State private var photos: [URL: UIImage] = [:]

    /// The name of the space that taps are measured in.
    private static let picture = "picture"

    var body: some View {
        if let scene = FloorScene.showing(floor) {
            GeometryReader { proxy in picture(scene, scene.places(in: house, on: floor), in: proxy.size) }
                .task { photos = await Self.load(scene.pictures) }
        } else {
            List(floor.rooms) { RoomRow(room: $0) }.padding(.vertical, 50)
        }
    }

    private func picture(_ scene: FloorScene, _ rooms: [FloorScene.Space.ID: Room], in size: CGSize) -> some View {
        let whole = scene.house
        // Leaves a little black around the house, and the bottom of the screen for the buttons.
        let scale = min(size.width * 0.93 / whole.width, size.height * 0.8 / whole.height)
        let fitted = CGSize(width: whole.width * scale, height: whole.height * scale)
        let frame = scene.frame(in: whole, of: fitted)
        let tap = { (point: CGPoint) in onTap(scene.room(at: point, in: frame.size)) }
        return ZStack {
            LitFloor(scene: scene, photos: photos, rooms: rooms, car: house.car, size: frame.size)
            if isShown {
                // For a tap that just misses a room.
                Color.clear.contentShape(.rect).onTapGesture(coordinateSpace: .named(Self.picture), perform: tap)
                ForEach(scene.spaces) { space in
                    if let room = rooms[space.id] { spot(for: space, room, frame.size, tap) }
                }
            }
            if let space = scene.spaces.first(where: { $0.id == outlined }) { outline(of: space, frame.size) }
        }
        .coordinateSpace(.named(Self.picture))
        .frame(width: frame.width, height: frame.height)
        .position(x: frame.midX, y: frame.midY)
        .frame(width: fitted.width, height: fitted.height)
        .position(x: size.width / 2, y: size.height * 0.47)
    }

    private func outline(of space: FloorScene.Space, _ size: CGSize) -> some View {
        let shape = PlanShape(space.outlines, in: CGRect(around: space.outlines.joined()))
        return shape.fill(.glow.opacity(0.25))
            .overlay { shape.stroke(.glow, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round)) }
            .shadow(color: .black, radius: 2)
            .placed(over: space, in: size)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func spot(
        for space: FloorScene.Space, _ room: Room, _ size: CGSize, _ tap: @escaping (CGPoint) -> Void
    ) -> some View {
        SpaceShape(space: space)
            .onTapGesture(coordinateSpace: .named(Self.picture), perform: tap)
            .onLongPressGesture(minimumDuration: 0.4) { onOpen(room) }
            .accessibilityElement()
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(room.lights.isEmpty ? room.name : "\(room.name) lights")
            .accessibilityValue(room.lights.isEmpty ? "" : room.status)
            // VoiceOver names the room before it is tapped, so it needs no step in between.
            .accessibilityAction(.default) { room.lights.isEmpty ? onOpen(room) : onSwitch(room) }
            .accessibilityAction(named: "Enter the room") { onOpen(room) }
            .placed(over: space, in: size)
    }

    @concurrent
    private nonisolated static func load(_ files: [URL]) async -> [URL: UIImage] {
        let photos = files.compactMap { file in UIImage(contentsOfFile: file.path).map { (file, $0) } }
        return Dictionary(photos) { first, _ in first }
    }
}
