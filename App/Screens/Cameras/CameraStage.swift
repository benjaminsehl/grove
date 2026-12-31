import SwiftUI

/// One of the cameras, larger than the others: its video when there is some, live or from the chosen moment.
struct CameraStage: View {
    let camera: Camera
    private let past = PastVideo.shared

    var body: some View {
        CameraThumbnail(camera: camera)
            .overlay {
                if past.position != nil {
                    PastCamera(camera: camera)
                } else {
                    live
                }
            }
            .overlay(alignment: .bottomLeading) {
                Text(camera.name)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .shadow(color: .black, radius: 6)
                    .padding(14)
                    .opacity(past.position != nil || LiveVideo.of(camera.id).isShowing ? 1 : 0)
            }
            .clipShape(.rect(cornerRadius: 20))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(camera.name)
            // Each camera plays its own part of the past.
            .id(camera.id)
            .modifier(WatchCamera(camera: camera, isNeeded: past.position == nil))
    }

    @ViewBuilder
    private var live: some View {
        let video = LiveVideo.of(camera.id)
        if video.isShowing {
            if let direct = video.direct { DirectVideoLayer(video: direct) } else { VideoLayer(player: video.player) }
        }
    }
}
