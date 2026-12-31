import SwiftUI

/// One speaker's volume, set with the Crown.
struct SpeakerPage: View {
    let id: MediaPlayer.ID
    @Environment(HouseStore.self) private var store

    var body: some View {
        if let speaker = store.house?.speakers.first(where: { $0.id == id }), let volume = speaker.volume {
            CrownValue(level: volume, step: 0.02, onChange: { store.set(.volume($0), on: speaker) }) {
                BigValue(text: $0.percent, name: speaker.name, detail: "Volume")
            }
        }
    }
}
