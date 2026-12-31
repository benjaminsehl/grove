import SwiftUI

/// A camera's video, whether it is live, and a button for its sound if it has any.
struct LiveCamera: View {
    let camera: Camera
    /// Whether something else on the screen says that it is live.
    var isTimed = false
    @Environment(HouseStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    /// A picture asked for while the video starts could hold the camera up.
    @State private var needsPictures = false

    var body: some View {
        VStack(spacing: 16) {
            picture
            if !isTimed || !video.isPlaying { status }
        }
        .toolbar {
            if video.isShowing, video.offersSound {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(video.hasSound ? "Turn sound off" : "Turn sound on", systemImage: video.hasSound ? "speaker.wave.2.fill" : "speaker.slash.fill") {
                        video.listen(!video.hasSound)
                    }
                }
            }
        }
    }

    private var video: LiveVideo { .of(camera.id) }

    /// It asks for video for as long as this holds.
    private var isWatching: Bool {
        camera.video != nil && camera.isReachable && store.status == .live && scenePhase != .background
    }

    /// The list just got a picture, so there is one to show while the video starts.
    private var hasPicture: Bool { store.cameras.latest[camera.id] != nil }

    /// The video lies over the newest picture, which shows until the video starts.
    private var picture: some View {
        let still = store.cameras.latest[camera.id]
        return CameraStill(picture: still)
            .overlay {
                Group {
                    if let direct = video.direct { DirectVideoLayer(video: direct) } else { VideoLayer(player: video.player) }
                }
                .opacity(video.isShowing ? 1 : 0)
            }
            .aspectRatio(still.size, contentMode: .fit)
            .modifier(PinchZoom())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("What the camera sees")
            .accessibilityAddTraits(.isImage)
            .modifier(FollowCamera(camera: camera, interval: .seconds(2), isNeeded: !video.isShowing && (needsPictures || !isWatching || !hasPicture)))
            .modifier(WatchCamera(camera: camera))
            .task {
                try? await Task.sleep(for: .seconds(6))
                needsPictures = true
            }
            .onDisappear { video.silence() }
    }

    private var status: some View {
        TimelineView(.periodic(from: .now, by: 10)) { context in
            let isLive = video.isPlaying
            Label {
                Text(text(at: context.date))
            } icon: {
                if isWatching, !isLive {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: isLive ? "dot.radiowaves.left.and.right" : "photo")
                }
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(isLive ? AnyShapeStyle(.ember) : AnyShapeStyle(.secondary))
        }
    }

    private func text(at now: Date) -> String {
        if video.isShowing { return video.isPlaying ? "Live" : "Waiting" }
        if let old = camera.status(of: store.cameras.latest[camera.id], at: now) { return old }
        return isWatching ? "Starting" : "Pictures only"
    }
}
