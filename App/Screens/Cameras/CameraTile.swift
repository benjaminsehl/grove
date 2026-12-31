import SwiftUI

/// What a camera sees. It opens the camera.
struct CameraTile: View {
    let camera: Camera
    /// Whether to have the video ready for a tap.
    var startsVideo = false

    var body: some View {
        NavigationLink(value: HomePage.camera(camera.id)) { CameraThumbnail(camera: camera) }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the camera")
            // After a minute nobody seems to be about to open it.
            .modifier(WatchCamera(camera: camera, limit: .seconds(60), isNeeded: startsVideo))
    }
}
