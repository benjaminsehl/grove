import SwiftUI

/// What a camera saw at the chosen moment, as a preview. It fills its place.
struct PastPicture: View {
    let camera: Camera.ID
    @Environment(HouseStore.self) private var store
    private let video = PastVideo.shared
    private let pictures = PastPictures.shared

    var body: some View {
        let isRecorded = store.history.recordings.starts[camera] != nil
        Color.card
            .overlay {
                if isRecorded, let picture = pictures.latest[camera] {
                    Image(uiImage: picture).resizable().scaledToFill()
                } else if !isRecorded {
                    Image(systemName: "video.slash").foregroundStyle(.secondary)
                }
            }
            .clipped()
            .onChange(of: video.position, initial: true) { _, position in
                if let position, isRecorded { pictures.show(camera, at: position, from: store.history) }
            }
    }
}
