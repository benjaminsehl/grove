import SwiftUI

/// The floors of the house, from the top down and all in the same place. The house follows a finger: up and
/// down through its floors, which the marker shows, and sideways when it is wider than the screen.
struct FloorPager: View {
    let house: House
    private let scenes: [FloorScenes]
    /// The frame that all floors share, in metres.
    private let frame: CGRect?
    @Binding var floor: Floor.ID
    let angle: HouseAngle
    /// How many times as wide as this view the house may be. What doesn't fit is a sideways drag away. A house without
    /// pictures is drawn, and always fits.
    let spread: CGFloat
    /// How far the marker stays above the lower edge.
    let markerLift: CGFloat
    /// The room whose controls are in view.
    let chosenRoom: Room.ID?
    let onTap: (Room) -> Void
    let onHold: (Room) -> Void
    let onOpen: (RoomEntrance) -> Void
    let onOpenCar: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.houseLight) private var light
    @Environment(\.displayScale) private var displayScale
    @State private var move: HouseMove
    @GestureState private var isHeld = false
    @State private var touch = HouseTouch()
    @State private var stage = FloorStage()
    @State private var size = CGSize.zero

    private static let settling = Animation.smooth(duration: 0.65)

    init(
        house: House, floors: [Floor], floor: Binding<Floor.ID>, angle: HouseAngle, spread: CGFloat = 1, markerLift: CGFloat = 0,
        chosenRoom: Room.ID? = nil, onTap: @escaping (Room) -> Void, onHold: @escaping (Room) -> Void, onOpen: @escaping (RoomEntrance) -> Void,
        onOpenCar: @escaping () -> Void
    ) {
        self.house = house
        scenes = floors.map { FloorScenes($0, of: house, from: angle) }
        frame = scenes.lazy.compactMap { $0.open?.scene.house }.first
        _floor = floor
        _move = State(initialValue: HouseMove(floor: floors.firstIndex { $0.id == floor.wrappedValue } ?? 0))
        self.angle = angle
        self.spread = frame == nil ? 1 : spread
        self.markerLift = markerLift
        self.chosenRoom = chosenRoom
        self.onTap = onTap
        self.onHold = onHold
        self.onOpen = onOpen
        self.onOpenCar = onOpenCar
    }

    private var floors: [Floor] { scenes.map(\.floor) }

    var body: some View {
        GeometryReader { proxy in
            let room = spare(in: proxy.size)
            ZStack {
                if grows, let frame {
                    FloorStageView(position: position, stage: stage, floors: scenes, house: frame, fillsIn: !isLoaded)
                        .zIndex(-Double(scenes.count))
                }
                ForEach(Array(scenes.enumerated()), id: \.element.floor.id) { index, _ in
                    storey(at: index)
                        .zIndex(-Double(index))
                        .allowsHitTesting(index == current)
                        .accessibilityHidden(index != current)
                }
            }
            .frame(width: proxy.size.width * spread, height: proxy.size.height)
            .offset(x: move.side(in: room))
            .frame(width: proxy.size.width, height: proxy.size.height)
            .contentShape(.rect)
            .simultaneousGesture(moving(over: proxy.size.width * 0.6, room: room))
        }
        .environment(\.houseTouch, touch)
        .background(FingerCounter(touch: touch))
        .overlay(alignment: .bottomTrailing) {
            FloorMarker(floors: floors, floor: Binding { nearest } set: { floor = $0 })
                .padding(.trailing)
                .padding(.bottom, markerLift)
                .animation(.snappy, value: markerLift)
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .environment(\.floorStage, grows ? stage : nil)
        .task(id: looks, priority: .utility) { await stage.update(to: looks) }
        .onChange(of: current) { if move.floor != current { withAnimation(Self.settling) { move.floor = current } } }
        .onChange(of: isHeld) { if !isHeld { letGoIfForgotten() } }
        .sensoryFeedback(.selection, trigger: nearest)
        .accessibilityScrollAction { edge in
            go(to: edge == .top || edge == .leading ? current - 1 : current + 1)
        }
    }

    private func storey(at index: Int) -> some View {
        FloorPicture(
            house: house, floor: scenes[index].floor, match: scenes[index].open, ground: index > 0 ? scenes[index - 1].ground : nil,
            below: index + 1 < scenes.count ? scenes[index + 1].closed : nil, isInView: index == current || !grows, chosenRoom: chosenRoom,
            onTap: onTap, onHold: onHold, onOpen: onOpen, onOpenCar: onOpenCar
        )
        .modifier(FloorRise(height: position - Double(index), isStaged: grows && stage.isReady(for: scenes), isLoaded: isLoaded))
    }

    /// Whether floors grow on top of each other. Otherwise they fade.
    private var grows: Bool { angle == .dollhouse && !reduceMotion }

    /// Whether the floor in view has its own pictures, with the ones around and under it.
    private var isLoaded: Bool {
        guard scenes.indices.contains(current) else { return false }
        let ground = current > 0 ? scenes[current - 1].ground : nil
        let below = current + 1 < scenes.count ? scenes[current + 1].closed : nil
        return [scenes[current].open, ground, below].allSatisfy { $0.map { stage.loaded.contains($0.scene.folder) } ?? true }
    }

    /// What the stage needs to have ready.
    private var looks: [FloorLook] {
        guard grows, size != .zero else { return [] }
        let density = scale(in: size) * displayScale
        return scenes.flatMap(\.matches).map { FloorLook($0, light: light, car: house.car, density: density) }
    }

    /// How many points a metre of the house takes.
    private func scale(in size: CGSize) -> CGFloat {
        frame.map { min(size.width * spread / $0.width, size.height / $0.height) } ?? 0
    }

    private var current: Int { floors.firstIndex { $0.id == floor } ?? 0 }

    private var position: Double { move.position(among: floors.count) }

    /// The floor that shows the most right now, also while a finger holds the house halfway.
    private var nearest: Floor.ID { floors[Int(position.rounded())].id }

    /// How far the house can go to either side before its edge shows.
    private func spare(in size: CGSize) -> CGFloat {
        max((frame?.width ?? 0) * scale(in: size) - size.width, 0) / 2
    }

    private func moving(over storey: CGFloat, room: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 14)
            .updating($isHeld) { _, isHeld, _ in isHeld = true }
            .onChanged { value in
                guard !touch.isShared else { return }
                // The house keeps the finger's speed when it lets go.
                var following = Transaction()
                following.tracksVelocity = true
                withTransaction(following) { move.follow(value.translation, over: storey) }
            }
            .onEnded { value in
                let end = touch.isShared ? nil : value.predictedEndTranslation
                withAnimation(Self.settling) { move.letGo(toward: end, over: storey, among: floors.count, room: room) }
                go(to: move.floor)
            }
    }

    /// iOS can take a finger away without an end to its drag, such as for a call.
    private func letGoIfForgotten() {
        Task {
            guard !isHeld, move.isHeld else { return }
            withAnimation(Self.settling) { move.letGo(toward: nil, over: 1, among: floors.count, room: 0) }
        }
    }

    private func go(to index: Int) {
        if floors.indices.contains(index), index != current { floor = floors[index].id }
    }
}
