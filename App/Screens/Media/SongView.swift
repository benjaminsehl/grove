import SwiftUI

/// The song a group of speakers is on: its cover, how far along it is, the buttons to play it, and where it plays.
struct SongView: View {
    let leader: MediaPlayer
    /// A speaker in the group on show. It changes when that speaker leaves the group.
    @Binding var member: MediaPlayer.ID?
    let showsRooms: Bool
    @Environment(HouseStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        VStack(spacing: 14) {
            if let title = leader.title {
                cover
                heading(title)
                if let progress = leader.progress {
                    SongProgressBar(progress: progress, isPlaying: isPlaying) { store.seek(leader, to: $0) }
                        // A new song starts over, also when a finger was still on the last one.
                        .id(title)
                }
                buttons
            } else {
                nothingPlaying
            }
            if showsRooms { RoomsBar(leader: leader, member: $member) }
        }
        .frame(maxWidth: .infinity)
    }

    private var isPlaying: Bool { leader.state == .playing }

    /// Steps back while the music is paused.
    private var cover: some View {
        AlbumArt(url: leader.artwork, corners: 12)
            // Leaves room on a phone for the favorites to show without scrolling.
            .frame(width: showsRooms ? 264 : 300)
            .shadow(color: .black.opacity(0.35), radius: 28, y: 16)
            .scaleEffect(isPlaying ? 1 : 0.88)
            .animation(reducesMotion ? nil : .spring(duration: 0.45, bounce: 0.25), value: isPlaying)
    }

    private func heading(_ title: String) -> some View {
        VStack(spacing: 3) {
            Text(title).font(.title2.weight(.bold)).lineLimit(2).minimumScaleFactor(0.8)
            if let artist = leader.artist { Text(artist).foregroundStyle(.secondary).lineLimit(1) }
        }
        .multilineTextAlignment(.center)
        .padding(.top, 6)
    }

    private var nothingPlaying: some View {
        HStack(spacing: 14) {
            AlbumArt(url: nil).frame(width: 72)
            Text("Nothing playing").font(.title2.weight(.bold))
            Spacer(minLength: 0)
        }
    }

    /// The outer two keep their places when they have nothing to do, so that play stays in the middle.
    private var buttons: some View {
        let isFromSpotify = leader.playlist != nil || leader.spotifyPage != nil
        return HStack(spacing: 0) {
            ZStack {
                if isFromSpotify, store.shelf.canEdit { SavePlayingButton(leader: leader) }
            }
            .frame(width: 44, height: 56)
            Spacer()
            skipButton("Previous", "backward.fill") { store.skipBack(leader) }
            Spacer()
            PlayButton(player: leader)
            Spacer()
            skipButton("Next", "forward.fill") { store.skipForward(leader) }
            Spacer()
            ZStack {
                if let page = leader.spotifyPage { spotifyLink(page) }
            }
            .frame(width: 44, height: 56)
        }
        .frame(maxWidth: 440)
    }

    private func spotifyLink(_ page: URL) -> some View {
        Link(destination: page) {
            Label("Open Spotify", systemImage: "arrow.up.right")
                .labelStyle(.iconOnly)
                .font(.title2)
                .frame(width: 44, height: 56)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func skipButton(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.title)
                .frame(width: 56, height: 56)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    SongView(leader: House.demo.speakers[0], member: .constant(nil), showsRooms: true)
        .padding()
        .modifier(DemoPreview())
}
