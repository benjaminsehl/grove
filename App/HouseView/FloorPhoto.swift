import SwiftUI

/// A floor of the house as it looks right now. Every room is as bright as its lights.
struct FloorPhoto: View {
    let scene: FloorScene
    let rooms: [FloorScene.Space.ID: Room]
    var car: Car?
    /// The ground that this floor is in.
    var ground: FloorScenes.Match?
    /// The floor that this one stands on, with its top on.
    var below: FloorScenes.Match?
    var showsNames = true
    /// The room whose controls are in view.
    var chosenRoom: Room.ID?
    /// Out of view it keeps no pictures in memory.
    var isInView = true
    var onTap: (Room) -> Void = { _ in }
    var onHold: (Room) -> Void = { _ in }
    /// Also gets where the picture is on the screen. Nil where no room can be opened.
    var onOpen: ((FloorScene.Space, CGRect) -> Void)?
    /// Nil where the car can't be tapped.
    var onOpenCar: (() -> Void)?
    @Environment(\.houseLight) private var light
    @Environment(\.isFloorOnStage) private var isOnStage
    @Environment(\.floorStage) private var stage
    @State private var loaded: Loaded?

    /// A picture whose files are in memory. It stays while the same floor loads from another angle.
    private struct Loaded {
        let scene: FloorScene
        let light: HouseLight
        let photos: [URL: UIImage]
        /// Keeps them in memory.
        let kept: [URL: FloorPhotos.Photo]

        @MainActor
        init(scene: FloorScene, light: HouseLight) async {
            self.scene = scene
            self.light = light
            kept = await FloorPhotos.photos(of: scene, in: light)
            photos = kept.mapValues(\.image.image)
        }
    }

    var body: some View {
        let scene = loaded?.scene ?? scene
        let house = scene.house
        ZStack {
            // An identity of its own lets two angles fade into each other.
            floor(scene, in: house).id(scene.folder).transition(.opacity)
        }
        .aspectRatio(house.width / house.height, contentMode: .fit)
        .task(id: Look(folder: self.scene.folder, light: light, isInView: isInView)) {
            if isInView { await load(self.scene, in: light) } else { await unload() }
        }
    }

    private struct Look: Equatable {
        let folder: URL
        let light: HouseLight
        let isInView: Bool
    }

    private func load(_ scene: FloorScene, in light: HouseLight) async {
        let next = await Loaded(scene: scene, light: light)
        guard !Task.isCancelled else { return }
        withAnimation(loaded == nil ? nil : .smooth) { loaded = next }
        stage?.note(scene, isLoaded: true)
    }

    /// The stage has a print of a floor that is out of view. Someone may come right back, so this waits a moment.
    private func unload() async {
        try? await Task.sleep(for: .seconds(2))
        guard !Task.isCancelled else { return }
        stage?.note(scene, isLoaded: false)
        loaded = nil
    }

    private func floor(_ scene: FloorScene, in house: CGRect) -> some View {
        GeometryReader { proxy in
            let frame = scene.frame(in: house, of: proxy.size)
            let corner = proxy.frame(in: .global).origin, place = frame.offsetBy(dx: corner.x, dy: corner.y)
            ZStack {
                if let below { shell(below, proxy.size) }
                ZStack { if let loaded { picture(scene, loaded, frame.size) } }
                    .frame(width: frame.width, height: frame.height)
                    .position(x: frame.midX, y: frame.midY)
                // It lies over the picture's edges but under the names. Laid out just like the floor above, it falls on the
                // same pixels as the garden there.
                if let ground { shell(ground, proxy.size) }
                controls(scene, place, frame.size)
                    .frame(width: frame.width, height: frame.height)
                    .position(x: frame.midX, y: frame.midY)
            }
            .modifier(RoomPinch(isEnabled: onOpen != nil, size: proxy.size) { point, scale in
                let inPicture = CGPoint(x: point.x - frame.minX, y: point.y - frame.minY)
                guard let space = scene.space(at: inPicture, in: frame.size), canOpen(space) else { return false }
                onOpen?(space, place.scaled(by: scale, around: CGPoint(x: corner.x + point.x, y: corner.y + point.y)))
                return true
            })
        }
    }

    private func shell(_ match: FloorScenes.Match, _ size: CGSize) -> some View {
        FloorShell(match: match, car: car, isInView: isInView).frame(width: size.width, height: size.height)
    }

    /// What can be touched, and the names.
    private func controls(_ scene: FloorScene, _ place: CGRect, _ size: CGSize) -> some View {
        ZStack {
            ForEach(scene.spaces.filter(canOpen)) { space in
                spot(for: space, size) { onOpen?(space, place) }
            }
            if let parked = scene.car, let car, car.isInGarage, let onOpenCar {
                CarSpot(car: car, frame: parked.frame, size: size, onOpen: onOpenCar)
            }
            if showsNames, loaded != nil || isOnStage { names(scene, size) }
        }
    }

    @ViewBuilder
    private func picture(_ scene: FloorScene, _ loaded: Loaded, _ size: CGSize) -> some View {
        LitFloor(scene: scene, photos: loaded.photos, rooms: rooms, car: car, size: size)
            .opacity(isOnStage ? 0 : 1)
            .animation(nil, value: isOnStage)
            // Gets darker together with the picture that was made for it.
            .environment(\.darkness, loaded.light.darkness)
        if let air = scene.air.flatMap({ loaded.photos[scene.url(of: $0)] }) {
            HouseWeather(light: loaded.light, air: air).modifier(FloorLabels())
        }
    }

    private func canOpen(_ space: FloorScene.Space) -> Bool {
        rooms[space.id] != nil || RoomPicture.folder(named: space.name) != nil
    }

    private func isChosen(_ space: FloorScene.Space) -> Bool {
        chosenRoom != nil && rooms[space.id]?.id == chosenRoom
    }

    private func spot(for space: FloorScene.Space, _ size: CGSize, open: @escaping () -> Void) -> some View {
        RoomSpot(
            space: space, room: rooms[space.id], isChosen: isChosen(space), size: size, onTap: onTap, onHold: onHold, onOpen: open
        )
    }

    private func names(_ scene: FloorScene, _ size: CGSize) -> some View {
        ZStack { ForEach(scene.spaces) { name(of: $0, size) } }.modifier(FloorLabels())
    }

    private func name(of space: FloorScene.Space, _ size: CGSize) -> some View {
        SpaceName(space: space, room: rooms[space.id], isChosen: isChosen(space))
            .position(x: space.label.x * size.width, y: space.label.y * size.height)
    }
}
