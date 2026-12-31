import SwiftUI

/// Keeps a camera's picture new while this view is on screen and the house answers.
struct FollowCamera: ViewModifier {
    private struct Key: Equatable {
        let camera: Camera.ID
        let isFollowing: Bool
    }

    let camera: Camera
    let interval: Duration
    var isNeeded = true
    @Environment(HouseStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        let isFollowing = isNeeded && camera.isReachable && store.status == .live && scenePhase != .background
        content.task(id: Key(camera: camera.id, isFollowing: isFollowing)) {
            if isFollowing { await store.cameras.follow(camera, every: interval) }
        }
    }
}
