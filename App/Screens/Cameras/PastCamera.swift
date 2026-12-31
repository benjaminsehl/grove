import SwiftUI

/// What a camera saw earlier.
struct PastCamera: View {
    let camera: Camera
    @Environment(HouseStore.self) private var store
    private let video = PastVideo.shared

    var body: some View {
        PastPicture(camera: camera.id)
            .overlay { VideoLayer(player: video.player).opacity(video.isShowing ? 1 : 0) }
            .overlay { if video.isMissing { Image(systemName: "video.slash").font(.title).foregroundStyle(.secondary) } }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(video.isMissing ? "Nothing recorded then" : "What the camera saw")
            .accessibilityAddTraits(.isImage)
            .task(id: video.choice) { await video.play(camera.id, from: store.history) }
    }
}
