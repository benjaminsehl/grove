import SwiftUI

/// The first screen: the house as it is lit now. A tap or the Crown picks a room, large or small, and then there are
/// buttons to switch its lights and to go in. While no room is picked, the ways to everything else are in their place.
struct HousePage: View {
    let house: House
    let open: (WatchPage) -> Void
    private let floors: [Floor]
    private let stops: [HouseStop]
    @Environment(HouseStore.self) private var store
    /// Which of the stops the Crown is at.
    @State private var stop: Int
    /// Where the Crown itself is. Only it changes this, because it skips a room when it is moved while it still settles.
    @State private var turn = 0.0
    @State private var steps = CrownSteps()
    /// When a finger last chose a room or a floor.
    @State private var lastTouch = Date.distantPast
    /// The room with a line around it: the one the Crown is at, or that was tapped.
    @State private var picked: FloorScene.Space.ID?
    /// Counts what happened to that room, to keep it picked for a while.
    @State private var moves = 0
    @State private var taps = 0
    @State private var switches = 0

    init(house: House, open: @escaping (WatchPage) -> Void) {
        self.house = house
        self.open = open
        let floors = house.picturedFloors, first = house.picturedFloor(nil)?.id
        let stops = HouseStop.all(on: floors)
        self.floors = floors
        self.stops = stops
        _stop = State(initialValue: stops.firstIndex { floors[$0.floor].id == first } ?? 0)
    }

    var body: some View {
        GeometryReader { proxy in
            storeys(proxy.size.height * 0.3)
                .contentShape(.rect)
                .simultaneousGesture(swipe)
                .overlay(alignment: .topLeading) {
                    header(isNarrow: proxy.size.width < 180).padding(.leading, 14).padding(.top, 12)
                }
                .overlay(alignment: .bottom) { buttons(proxy.size.width).animation(.snappy, value: pickedRoom?.id) }
        }
        .ignoresSafeArea()
        .background(.black)
        .toolbar(.hidden, for: .navigationBar)
        .focusable()
        .digitalCrownRotation(
            Binding { turn } set: { move(to: $0) },
            // Far more than there are rooms, so it never meets an end.
            from: -10_000, through: 10_000, by: 1, sensitivity: .medium
        )
        .digitalCrownAccessory(.hidden)
        // A room that nobody does anything with makes way for the whole house again.
        .task(id: moves) {
            try? await Task.sleep(for: .seconds(12))
            if !Task.isCancelled { picked = nil }
        }
        .sensoryFeedback(.selection, trigger: taps)
        .sensoryFeedback(.impact, trigger: switches)
    }

    /// All floors in the same place. The others wait above and below, out of sight.
    private func storeys(_ distance: CGFloat) -> some View {
        ZStack {
            ForEach(Array(floors.enumerated()), id: \.element.id) { index, floor in
                storey(floor, at: index)
                    .offset(y: Double(index - current) * distance)
                    .opacity(index == current ? 1 : 0)
                    .allowsHitTesting(index == current)
                    .accessibilityHidden(index != current)
            }
        }
        .animation(.smooth(duration: 0.45), value: current)
    }

    private func storey(_ floor: Floor, at index: Int) -> some View {
        let isShown = index == current
        return HouseFloor(
            house: house, floor: floor, isShown: isShown, outlined: isShown ? picked : nil,
            onTap: tap, onSwitch: toggle, onOpen: { open(.room($0.id)) }
        )
    }

    @ViewBuilder
    private func buttons(_ width: CGFloat) -> some View {
        if let room = pickedRoom {
            RoomButtons(room: room, onSwitch: { toggle(room) }, onEnter: { open(.room(room.id)) }).transition(.opacity)
        } else {
            HouseButtons(hasCameras: !house.cameras.isEmpty, width: width, open: open).transition(.opacity)
        }
    }

    private func header(isNarrow: Bool) -> some View {
        HStack(alignment: .top, spacing: 7) {
            AroundButton(house: house) { open(.around) }
            if floors.indices.contains(current) {
                HouseTitle(floor: floors[current], room: pickedRoom, open: open)
                    // On a small Watch a name only fits below the time.
                    .padding(.top, isNarrow ? 11 : 0)
            }
        }
        // Leaves room for the time.
        .padding(.trailing, isNarrow ? 8 : 64)
    }

    /// The floor in view, counted from the top as `floors` is.
    private var current: Int { stops.indices.contains(stop) ? stops[stop].floor : 0 }

    private var pickedRoom: Room? {
        guard let picked, floors.indices.contains(current) else { return nil }
        return FloorScene.showing(floors[current])?.places(in: house, on: floors[current])[picked]
    }

    /// Each click goes to the next room. While no room is picked, the first click shows which one it is at.
    private func move(to value: Double) {
        turn = value
        let clicks = steps.count(to: value)
        // Just after a tap the Crown may still be settling from before it.
        guard clicks != 0, stops.indices.contains(stop), lastTouch.distance(to: .now) > 0.5 else { return }
        let isLost = picked == nil && stops[stop].space != nil
        stop = min(max(stop + clicks - (isLost ? clicks.signum() : 0), 0), stops.count - 1)
        pick(stops[stop].space)
    }

    private func pick(_ space: FloorScene.Space.ID?) {
        picked = space
        moves += 1
    }

    private func tap(_ space: FloorScene.Space.ID?) {
        lastTouch = .now
        taps += 1
        pick(space)
        // The Crown goes on from here.
        let floor = current
        if let index = stops.firstIndex(where: { $0.floor == floor && $0.space == space }) { stop = index }
    }

    private func toggle(_ room: Room) {
        guard !room.reachableLights.isEmpty else { return }
        moves += 1
        switches += 1
        store.toggle(room)
    }

    /// A finger changes floors at once.
    private var swipe: some Gesture {
        DragGesture(minimumDistance: 20).onEnded { value in
            let way = value.translation
            guard abs(way.height) > max(abs(way.width), 30) else { return }
            let next = current + (way.height > 0 ? -1 : 1)
            guard let index = stops.firstIndex(where: { $0.floor == next }) else { return }
            lastTouch = .now
            stop = index
            pick(nil)
        }
    }
}

#Preview {
    NavigationStack { HousePage(house: .demo) { _ in } }.modifier(DemoPreview())
}
