import SwiftUI

/// Keeps a camera's video playing while this view is on screen and the house answers.
struct WatchCamera: ViewModifier {
    let camera: Camera
    /// How long at most, if the view only expects someone to want the video.
    var limit: Duration?
    var isNeeded = true
    @Environment(HouseStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        let isWatching = isNeeded && camera.isReachable && store.status == .live && scenePhase != .background
        content.task(id: isWatching ? camera.videos : []) {
            guard isWatching, !camera.videos.isEmpty else { return }
            let watching = Task { await LiveVideo.of(camera.id).watch(camera, from: store.cameras) }
            await withTaskCancellationHandler {
                if let limit {
                    try? await Task.sleep(for: limit)
                    watching.cancel()
                }
                await watching.value
            } onCancel: {
                watching.cancel()
            }
        }
    }
}
