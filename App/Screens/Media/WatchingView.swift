import SwiftUI

/// The film, game or TV that is on: its picture, one button that turns off all it needs, the remote and the volume.
struct WatchingView: View {
    let player: MediaPlayer
    let onRemote: () -> Void
    @Environment(HouseStore.self) private var store

    var body: some View {
        VStack(spacing: 14) {
            picture
            if hasHeading { heading.padding(.top, 6) }
            if let progress = player.progress {
                SongProgressBar(progress: progress, isPlaying: player.state == .playing) { store.seek(player, to: $0) }
                    .id(player.title)
            }
            if player.kind == .streamer { playback }
            HStack(spacing: 12) {
                ringButton("Turn off", "power") { store.turnOff(player) }.disabled(store.status != .live)
                if let sound = store.house?.sound(of: player), sound.isOn { ScreenVolume(player: player, sound: sound) }
                if player.kind != .streamer, store.isStarting(player) { Starting() }
            }
            .frame(maxWidth: 440)
        }
        .frame(maxWidth: .infinity)
    }

    /// An app that doesn't say what is on already has its name in the picture.
    private var hasHeading: Bool { player.title != nil || app == nil }

    private var app: ScreenApp? { store.app(on: player) }

    /// Films come with wide pictures and with posters, so it keeps their shape.
    private var picture: some View {
        AsyncImage(url: player.artwork) { image in
            image.resizable().scaledToFit().clipShape(.rect(cornerRadius: 14))
        } placeholder: {
            plate.clipShape(.rect(cornerRadius: 14)).aspectRatio(16 / 9, contentMode: .fit)
        }
        .frame(maxWidth: 440, maxHeight: 230)
        .shadow(color: .black.opacity(0.35), radius: 28, y: 16)
        .onTapGesture { if player.remote != nil { onRemote() } }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var plate: some View {
        if let app {
            AppPlate(app: app)
        } else {
            Image(systemName: player.kind == .console ? "gamecontroller.fill" : "play.tv.fill")
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.button)
        }
    }

    private var heading: some View {
        VStack(spacing: 3) {
            Text(title).font(.title2.weight(.bold)).lineLimit(2).minimumScaleFactor(0.8)
            if let detail { Text(detail).foregroundStyle(.secondary).lineLimit(1) }
        }
        .multilineTextAlignment(.center)
    }

    private var title: String {
        player.title ?? app?.name ?? (player.kind == .console ? "Xbox" : player.source ?? store.house?.groupName(of: player) ?? player.name)
    }

    /// Where it comes from, unless that is already the title.
    private var detail: String? {
        let origin = player.kind == .console ? "Xbox" : app?.name ?? player.source
        return origin == title ? nil : origin
    }

    /// Only a film has something to play and skip.
    private var playback: some View {
        HStack(spacing: 32) {
            skipButton("Back 10 seconds", "gobackward.10", .skipBack)
            if store.isStarting(player) { Starting() } else { PlayButton(player: player) }
            skipButton("Ahead 10 seconds", "goforward.10", .skipForward)
        }
        .disabled(store.status != .live)
    }

    private func skipButton(_ title: LocalizedStringKey, _ symbol: String, _ button: RemoteButton) -> some View {
        Button { store.press(button, on: player) } label: {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.title)
                .frame(width: 56, height: 56)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(player.remote == nil)
    }

    private func ringButton(_ title: LocalizedStringKey, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.title2)
                .frame(width: 56, height: 56)
                .background(.button, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
    }
}

/// In the place of the play button until there is a picture.
private struct Starting: View {
    var body: some View {
        ProgressView()
            .tint(.ember)
            .frame(width: 56, height: 56)
            .background(.button, in: .circle)
            .accessibilityLabel("Starting")
    }
}

/// How loud a screen is. Some TVs only go louder or softer.
private struct ScreenVolume: View {
    let player: MediaPlayer
    /// What its sound comes from.
    let sound: MediaPlayer
    @Environment(HouseStore.self) private var store

    var body: some View {
        HStack(spacing: 14) {
            if sound.canSetVolume, let volume = sound.volume {
                icon.padding(.leading, 18)
                LevelSlider(name: "Volume", level: volume) { store.setVolume(ofGroup: sound, to: $0) }
                    .tint(.primary)
                    .padding(.trailing, 18)
            } else {
                step("Softer", "minus", isLouder: false)
                icon.frame(maxWidth: .infinity)
                step("Louder", "plus", isLouder: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 56)
        .background(.button, in: .capsule)
    }

    private var icon: some View {
        Image(systemName: "speaker.wave.2.fill").font(.subheadline).accessibilityHidden(true)
    }

    private func step(_ title: LocalizedStringKey, _ symbol: String, isLouder: Bool) -> some View {
        Button { store.stepVolume(of: player, isLouder: isLouder) } label: {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.title3.weight(.semibold))
                .frame(width: 64, height: 56)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
    }
}

#Preview {
    if let streamer = House.demo.theatre?.streamer {
        WatchingView(player: streamer) {}.padding().modifier(DemoPreview())
    }
}
