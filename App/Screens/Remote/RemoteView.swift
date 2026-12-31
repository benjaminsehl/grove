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
                keys
                RemoteVolume(player: player)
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
        HStack(spacing: 32) {
            key("Back", "chevron.left", size: 72) { store.press(.back, on: player) }
            key("Play or pause", "playpause.fill", size: 88) { store.togglePlaying(player) }
            key("Home", "tv", size: 72) { store.press(.home, on: player) }
        }
        .padding(.vertical, 4)
    }

    private var isReady: Bool { store.status == .live && store.takesButtons(player) }

    private var room: Room? {
        player.kind == .tv ? player.room.flatMap { store.house?.room($0) } : store.house?.theatreRoom
    }

    private func key(_ title: LocalizedStringKey, _ symbol: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button {
            presses += 1
            action()
        } label: {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font((size > 80 ? Font.title : .title2).weight(.semibold))
                .frame(width: size, height: size)
                .background(.card, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
    }
}

/// How loud it is. Some TVs only go louder or softer.
private struct RemoteVolume: View {
    let player: MediaPlayer
    @Environment(HouseStore.self) private var store
    @State private var presses = 0

    var body: some View {
        RemoteLevel(symbol: "speaker.wave.2.fill") {
            if let sound = store.house?.sound(of: player), sound.canSetVolume {
                LevelSlider(name: "Volume", level: sound.volume ?? 0) { store.setVolume(ofGroup: sound, to: $0) }
                    .tint(.primary)
                    .disabled(sound.volume == nil)
            } else {
                step("Softer", "minus", isLouder: false)
                step("Louder", "plus", isLouder: true)
            }
        }
        .sensoryFeedback(.impact, trigger: presses)
    }

    private func step(_ title: LocalizedStringKey, _ symbol: String, isLouder: Bool) -> some View {
        Button {
            presses += 1
            store.stepVolume(of: player, isLouder: isLouder)
        } label: {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.title3.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(.card, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
    }
}

/// A symbol, and beside it what sets how much there is of it. The rows line up.
private struct RemoteLevel<Control: View>: View {
    let symbol: String
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).foregroundStyle(.secondary).frame(width: 28).accessibilityHidden(true)
            control
        }
        .padding(.horizontal, 8)
        .frame(minHeight: 44)
    }
}

/// How bright the room is.
private struct RemoteLights: View {
    let room: Room

    var body: some View {
        RemoteLevel(symbol: "lightbulb.fill") {
            if room.dimmers.isEmpty {
                Spacer()
                RoomToggle(room: room)
            } else {
                LightSlider(name: "\(room.name) brightness", lights: room.lights, level: room.brightness)
            }
        }
    }
}

#Preview {
    if let streamer = House.demo.theatre?.streamer {
        RemoteView(player: streamer).padding().modifier(DemoPreview())
    }
}
