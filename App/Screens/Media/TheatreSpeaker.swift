import SwiftUI

/// The theatre's receiver under the other speakers. It can't join their group, so a tap plays the same music there too.
struct TheatreSpeaker: View {
    let receiver: MediaPlayer
    /// The group whose music it takes over.
    let leader: MediaPlayer
    @Environment(HouseStore.self) private var store
    @Environment(SpotifyAccount.self) private var spotify

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SpeakerRow(speaker: receiver, isPlayingHere: isPlaying) {
                if isPlaying { store.set(.playing(false), on: receiver) } else { Task { await play() } }
            }
            .disabled(store.starting.isReceiverStarting || !(isPlaying || spotify.mayPlay))
            .padding(.horizontal, 16)
            .cardBackground()
            if !spotify.mayPlay { SpotifySignInCard() }
        }
    }

    private var isPlaying: Bool { receiver.hasMusic && receiver.state == .playing }

    /// Comes in where the other rooms are.
    private func play() async {
        let known = store.starting.music + store.shelf.settings.favorites.map(\.music)
        guard leader.title != nil, let music = await spotify.source(of: leader, known: known) else {
            store.notice = "Choose something from Spotify first, then add \(receiver.name)"
            return
        }
        let start = leader.spotifySong.map {
            MusicStart(song: $0.uri, second: leader.progress?.elapsed(at: .now, isPlaying: leader.state == .playing) ?? 0)
        }
        await store.play(music, onReceiver: receiver, volume: receiver.startingVolume, isShuffled: false, from: start)
    }
}

#Preview {
    ScrollView {
        SpeakerVolumes(leader: House.demo.speakers[0], member: .constant(nil)).padding()
    }
    .modifier(DemoPreview())
}
