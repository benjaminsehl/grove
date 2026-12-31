import SwiftUI

/// Lies over the bottom of the house. Closed, it has the scenes for the time of day. Pulled up, it adds the other scenes
/// and what matters in the house. A tapped room takes the place of all that but the alarm, until a tap on the handle or a
/// pull down. It is as tall with a room as with the scenes, so that no tap puts a control under the finger.
struct HomeDrawer: View {
    let house: House
    /// The room tapped last.
    let room: Room?
    /// Rooms that can't be tapped in the house.
    let hiddenRooms: [Room]
    /// The height of the screen it can fill.
    let space: CGFloat
    /// The height of what it shows when closed.
    @Binding var firstHeight: CGFloat
    /// Shows a room, or the house again.
    let onChoose: (Room.ID?) -> Void
    /// How tall the first scenes are, which a room fills as well.
    @State private var sceneHeight = DrawerSize.scene
    /// Whether the alarm is above the scenes. In an open drawer it would push them down, so it only moves in a closed one.
    @State private var isAlarmNear = false
    @State private var isAlarmMoving = false

    var body: some View {
        PullDrawer(
            subject: room?.id, space: space, firstHeight: $firstHeight, isMoving: isAlarmMoving,
            exit: room.map { room in DrawerExit(name: "Close \(room.name)") { onChoose(nil) } }
        ) { touch in
            TimelineView(.everyMinute) { context in
                VStack(spacing: DrawerSize.gap) {
                    // Above the scenes, so that they stay under the thumb when it comes.
                    if let alarm = house.alarm, isAlarmNear { AlarmBar(alarm: alarm) }
                    if let room {
                        RoomBar(house: house, room: room, height: sceneHeight)
                    } else {
                        SceneTiles(house: house, part: .first)
                            .gesture(touch.drag)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sceneHeight = $0 }
                    }
                }
                .task(id: [house.isAlarmNear(at: context.date), touch.isOpen]) {
                    if !touch.isOpen { await moveAlarm(isNear: house.isAlarmNear(at: context.date)) }
                }
            }
        } more: { touch in
            if let room {
                RoomPanel(house: house, room: room)
            } else {
                SceneTiles(house: house, part: .others).gesture(touch.drag)
                HousePanel(controls: controls) { onChoose($0.id) }
            }
        }
    }

    /// The alarm is in one place at a time.
    private var controls: HouseControls {
        var controls = house.controls(for: hiddenRooms)
        if isAlarmNear { controls.alarm = nil }
        return controls
    }

    private func moveAlarm(isNear: Bool) async {
        guard isNear != isAlarmNear else { return }
        // Someone who just tapped Disarm would tap the house next, where the row was.
        if !isNear { try? await Task.sleep(for: .seconds(1.5)) }
        guard !Task.isCancelled else { return }
        isAlarmMoving = true
        withAnimation(.snappy) { isAlarmNear = isNear }
        try? await Task.sleep(for: .seconds(0.6))
        isAlarmMoving = false
    }
}

#Preview {
    HomeView()
        .modifier(DemoPreview())
}
