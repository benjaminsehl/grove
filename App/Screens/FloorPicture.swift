import SwiftUI

/// A floor as it really looks, or as a drawn plan until it has a finished picture. Rooms that aren't in a plan
/// get buttons at the bottom. Without a plan it is a list.
struct FloorPicture: View {
    let house: House
    let floor: Floor
    /// Nil without a finished picture.
    let match: FloorScenes.Match?
    /// The ground that it is in.
    var ground: FloorScenes.Match?
    /// The floor that it stands on.
    var below: FloorScenes.Match?
    var isInView = true
    var chosenRoom: Room.ID?
    let onTap: (Room) -> Void
    let onHold: (Room) -> Void
    let onOpen: (RoomEntrance) -> Void
    let onOpenCar: () -> Void

    var body: some View {
        if let match {
            let scene = match.scene, rooms = match.rooms
            FloorPhoto(
                scene: scene, rooms: rooms, car: house.car, ground: ground, below: below, chosenRoom: chosenRoom, isInView: isInView,
                onTap: onTap, onHold: onHold
            ) { space, frame in
                if let page = house.page(for: rooms[space.id], named: space.name, heading: scene.relief?.yaw) {
                    onOpen(RoomEntrance(page: page, space: space, scene: scene, rooms: rooms, car: house.car, frame: frame))
                }
            } onOpenCar: {
                onOpenCar()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let plans = FloorPlans.house, let plan = plans.plan(for: floor) {
            VStack(spacing: 12) {
                HousePicture(plan: plan, rooms: floor.rooms, area: plans.frame(around: plan)) { room, space in
                    PictureRoom(room: room, space: space) { onTap(room) }
                }
                    .padding(.horizontal)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                others(floor.rooms.filter { plan.space(for: $0) == nil })
            }
        } else {
            ScrollView { RoomRows(rooms: floor.rooms) }
        }
    }

    @ViewBuilder
    private func others(_ rooms: [Room]) -> some View {
        let switchable = rooms.filter { !$0.lights.isEmpty }
        if !switchable.isEmpty {
            ScrollView(.horizontal) {
                HStack { ForEach(switchable) { chip($0) } }
            }
            .scrollIndicators(.hidden)
        }
    }

    private func chip(_ room: Room) -> some View {
        Button(room.name, systemImage: room.isLit ? "lightbulb.fill" : "lightbulb") { onTap(room) }
            .buttonStyle(.bordered)
            .tint(room.isLit ? .ember : .primary)
            .frame(minHeight: 44)
            .disabled(room.reachableLights.isEmpty)
            .accessibilityValue(room.isLit ? "On" : "Off")
    }
}
