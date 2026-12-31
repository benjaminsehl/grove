import SwiftUI

/// Scans one room.
struct RoomScanView: View {
    let place: Place
    let scanner: RoomScanner

    @State private var attempt = 0
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ScanScreen(
            title: place.room, phase: scanner.phase, photos: scanner.photos,
            finish: scanner.finish, scanAgain: { attempt += 1 },
            saveAgain: scanner.canSaveAgain ? { Task { await scanner.saveAgain() } } : nil
        ) {
            if let view = scanner.view { CameraView(view: view).id(ObjectIdentifier(view)) }
            if let preview = scanner.depthChecker.preview {
                // The sensor sits sideways in the phone.
                Image(decorative: preview, scale: 1, orientation: .right).resizable().scaledToFit()
            }
        }
        .task(id: attempt) { await scanner.start(place) }
        .onDisappear(perform: scanner.closeCamera)
        .onChange(of: scenePhase) {
            // iOS stops the camera in the background, so save what there is.
            if scenePhase == .background { scanner.finish() }
        }
    }
}
