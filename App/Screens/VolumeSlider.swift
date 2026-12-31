import SwiftUI

struct VolumeSlider: View {
    let player: MediaPlayer
    @Environment(HouseStore.self) private var store

    var body: some View {
        LevelSlider(name: "\(player.name) volume", level: player.volume ?? 0) { store.set(.volume($0), on: player) }
    }
}
