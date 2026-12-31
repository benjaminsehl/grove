import SwiftUI

/// Photographs a room, one side of the house or a piece of furniture while the person moves around it.
struct SurfaceScanView: View {
    let place: Place
    /// Told how many photos there are once they're saved.
    var onSave: (Int) -> Void = { _ in }

    @State private var scanner: SurfaceScanner
    @Environment(\.scenePhase) private var scenePhase

    init(place: Place, library: ScanLibrary, onSave: @escaping (Int) -> Void = { _ in }) {
        self.place = place
        self.onSave = onSave
        _scanner = State(initialValue: SurfaceScanner(library: library))
    }

    var body: some View {
        ScanScreen(
            title: place.thing == nil ? place.room : "Walk around it", phase: scanner.phase, photos: scanner.photos,
            finish: scanner.finish, showsSides: place.thing != nil
        ) {
            CameraView(view: scanner.view)
        }
        .task { await scanner.start(place) }
        .onChange(of: scanner.phase) { if scanner.phase == .saved { onSave(scanner.photos.count) } }
        .onChange(of: scenePhase) {
            // iOS stops the camera in the background, so save what there is.
            if scenePhase == .background { scanner.finish() }
        }
    }
}
