import SwiftUI

/// The remote of any screen: a trackpad, the few buttons there are, the volume and the lights of the room. While it is
/// open, the volume buttons of the phone move the sound of the room.
struct RemoteView: View {
    let player: MediaPlayer
    @Environment(HouseStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var presses = 0

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 14) {
                Trackpad { store.press($0, on: player) }
                GeometryReader { space in
                    HStack(spacing: 12) {
                        keys
                        VolumeRocker(player: player).frame(width: (space.size.width - 24) / 3)
                    }
                }
                .frame(height: 160)
            }
            .disabled(!isReady)
            .opacity(isReady ? 1 : 0.5)
            if let room { RemoteLights(room: room) }
        }
        .background {
            // Coming back to the app starts over, because the volume may have changed since.
            if isReady, scenePhase == .active {
                VolumeButtons { store.stepVolume(of: player, isLouder: $0) }.frame(width: 1, height: 1)
            }
        }
        .sensoryFeedback(.impact, trigger: presses)
    }

    private var keys: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                key("Back", "chevron.left") { store.press(.back, on: player) }
                key("Home", "tv") { store.press(.home, on: player) }
            }
            key("Play or pause", "playpause.fill") { store.togglePlaying(player) }
        }
    }

    private var isReady: Bool { store.status == .live && store.takesButtons(player) }

    private var room: Room? {
        player.kind == .tv ? player.room.flatMap { store.house?.room($0) } : store.house?.theatreRoom
    }

    private func key(_ title: LocalizedStringKey, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            presses += 1
            action()
        } label: {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.title2.weight(.semibold))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.card, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}

/// Louder and softer, filled as far as the volume is up.
private struct VolumeRocker: View {
    let player: MediaPlayer
    @Environment(HouseStore.self) private var store
    @State private var presses = 0

    var body: some View {
        VStack(spacing: 0) {
            step("Louder", "plus", isLouder: true)
            step("Softer", "minus", isLouder: false)
        }
        .background {
            GeometryReader { space in
                Rectangle()
                    .fill(.primary.opacity(0.12))
                    .frame(height: space.size.height * level)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
            .animation(.easeOut(duration: 0.15), value: level)
        }
        .background(.card)
        .clipShape(.capsule)
        .sensoryFeedback(.impact, trigger: presses)
    }

    private var level: Double { store.house?.sound(of: player)?.volume ?? 0 }

    private func step(_ title: LocalizedStringKey, _ symbol: String, isLouder: Bool) -> some View {
        Button {
            presses += 1
            store.stepVolume(of: player, isLouder: isLouder)
        } label: {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.title2.weight(.semibold))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
    }
}

/// How bright the room is.
private struct RemoteLights: View {
    let room: Room

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: "lightbulb.fill").foregroundStyle(.secondary).accessibilityHidden(true)
            if room.dimmers.isEmpty {
                Spacer()
                RoomToggle(room: room)
            } else {
                LightSlider(name: "\(room.name) brightness", lights: room.lights, level: room.brightness)
            }
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 44)
    }
}

#Preview {
    if let streamer = House.demo.theatre?.streamer {
        RemoteView(player: streamer).padding().modifier(DemoPreview())
    }
}
