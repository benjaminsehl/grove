import SwiftUI

/// What an iPad shows when it is left out: the time, the house and the everyday scenes, to be read from across a room.
struct CounterView: View {
    let onOpen: () -> Void
    @Environment(HouseStore.self) private var store
    @Environment(FloorChoice.self) private var choice
    @Environment(\.houseLight) private var light

    var body: some View {
        GeometryReader { proxy in
            let isWide = proxy.size.width > proxy.size.height
            let textSize = min(proxy.size.width, proxy.size.height) / 30
            let layout = isWide
                ? AnyLayout(HStackLayout(alignment: .top, spacing: 32))
                : AnyLayout(VStackLayout(alignment: .leading, spacing: 32))
            VStack(spacing: 36) {
                layout {
                    clock(textSize)
                        .frame(width: isWide ? proxy.size.width * 0.42 : nil, alignment: .leading)
                    picture.frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                if let house = store.house { scenes(house) }
            }
            .padding(48)
        }
        .background { HouseSky(light: light) }
        .contentShape(.rect)
        .onTapGesture(perform: onOpen)
    }

    private func clock(_ textSize: CGFloat) -> some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 8) {
                TimelineView(.everyMinute) { timeline in
                    Text(timeline.date, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
                        .font(.system(size: textSize * 6, weight: .bold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
                if let house = store.house {
                    StatusLine(house: house, font: .system(size: textSize, weight: .medium))
                    ForEach(facts(about: house), id: \.self) { fact in
                        Text(fact)
                            .font(.system(size: textSize, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .multilineTextAlignment(.leading)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the app")
    }

    /// The floor last looked at in the app. Its rooms can't be tapped here.
    @ViewBuilder
    private var picture: some View {
        if let house = store.house, let floor = house.picturedFloor(choice.floor) {
            Group {
                if let scene = FloorScene.showing(floor) {
                    FloorPhoto(scene: scene, rooms: scene.rooms(in: house, on: floor), car: house.car, showsNames: false)
                } else if let plan = FloorPlans.house?.plan(for: floor) {
                    HousePicture(plan: plan, rooms: floor.rooms) { RoomGlow(room: $0, space: $1, showsName: false) }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private func scenes(_ house: House) -> some View {
        HStack(spacing: 18) {
            ForEach(house.everydayScenes) { scene in
                Button { store.run(scene) } label: {
                    Label {
                        Text(scene.name).lineLimit(1).minimumScaleFactor(0.7)
                    } icon: {
                        Image(systemName: scene.symbol).foregroundStyle(.ember)
                    }
                    .font(.title2.weight(.semibold))
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 104)
                    .contentShape(.rect)
                    .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 28))
                }
            }
        }
        .buttonStyle(.plain)
    }

    /// The doors and the temperature. Only live ones are shown, because old ones would look like the real thing.
    private func facts(about house: House) -> [String] {
        guard store.status == .live else { return [] }
        let doors = house.doors.map { "\($0.name): \($0.status(isMoving: store.isPending($0.id)))" }
        let temperature = house.temperature
        return doors + [temperature.map { "\($0.degrees) inside" }].compactMap(\.self)
    }
}

#Preview(traits: .landscapeLeft) {
    CounterView {}
        .modifier(DemoPreview())
}
