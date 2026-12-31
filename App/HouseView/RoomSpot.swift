import SwiftUI

/// The part of a floor's picture that stands for a room. A tap picks the room, two taps go in, and only a firm press
/// switches its lights. The room answers as soon as the finger lands, by turning toward what the press will do.
struct RoomSpot: View {
    let space: FloorScene.Space
    /// Nil for a room that Home Assistant doesn't know. There is only its picture, so everything opens that.
    let room: Room?
    var isChosen = false
    /// The size of the whole picture.
    let size: CGSize
    let onTap: (Room) -> Void
    let onHold: (Room) -> Void
    let onOpen: () -> Void
    @State private var taps = 0
    @State private var openings = 0
    @State private var isPressed = false
    /// Whether the press will turn the lights off.
    @State private var darkens = false
    /// Whether the lights were switched by it. The room then stays as it is until they change, or it would flash in between.
    @State private var hasSwitched = false

    /// Two beats, which say that it is done. Everything else here is a single one.
    private static let done = UINotificationFeedbackGenerator()

    var body: some View {
        SpaceShape(space: space)
            .modifier(RoomPress(onTap: tap, onDoubleTap: { if room != nil { open() } }, onHold: hold, isPressed: $isPressed))
            .overlay { if canSwitch { answer } }
            .onChange(of: isPressed) {
                guard isPressed, canSwitch else { return }
                darkens = room?.isLit == true
                hasSwitched = false
                // Ready ahead of time, so that it comes together with the lights.
                Self.done.prepare()
            }
            .sensoryFeedback(.selection, trigger: taps)
            .sensoryFeedback(.impact, trigger: openings)
            .accessibilityElement()
            .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
            .accessibilityLabel(room?.name ?? space.name)
            .accessibilityValue(room?.status ?? "")
            .accessibilityHint(room == nil ? "Opens a picture to look around in" : "")
            .accessibilityAction(.default, tap)
            .accessibilityActions {
                if let room, canSwitch {
                    Button("Turn the lights \(room.isLit ? "off" : "on")", action: hold)
                }
                Button("Open the room", action: open)
            }
            .placed(over: space, in: size)
    }

    private var canSwitch: Bool { room?.reachableLights.isEmpty == false }

    private var answer: some View {
        PlanShape(space.outlines, in: CGRect(around: space.outlines.joined()))
            .fill(darkens ? .black : .glow)
            .opacity(isPressed ? 0.35 : 0)
            .animation(isPressed ? .easeOut(duration: RoomPress.hold) : hasSwitched ? .easeIn(duration: 0.5) : .easeOut(duration: 0.15), value: isPressed)
            .allowsHitTesting(false)
    }

    private func tap() {
        guard let room else { return open() }
        taps += 1
        onTap(room)
    }

    private func hold() {
        guard let room else { return open() }
        guard canSwitch else { return }
        Self.done.notificationOccurred(.success)
        hasSwitched = true
        onHold(room)
    }

    private func open() {
        openings += 1
        onOpen()
    }
}
