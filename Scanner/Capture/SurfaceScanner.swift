import ARKit
import Observation
import RealityKit

/// Photographs a room, the outside or a piece of furniture from many sides at the camera's full resolution. It works
/// without LiDAR, and also saves distances and a rough 3D surface on a phone that has it.
@MainActor
@Observable
final class SurfaceScanner {
    private(set) var phase = ScanPhase.preparing
    let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
    let photos = PhotoRecorder()

    private let library: ScanLibrary
    private var scan: Scan?

    init(library: ScanLibrary) {
        self.library = library
    }

    func start(_ place: Place) async {
        guard await CameraAccess.isAllowed() else {
            phase = .failed(CameraAccess.refusal)
            return
        }
        guard !Task.isCancelled, phase == .preparing else { return }
        guard ARWorldTrackingConfiguration.isSupported else {
            phase = .failed("This device can’t follow where its camera is, so it can’t scan.")
            return
        }
        var scan = Scan(place: place)
        scan.isSharp = true
        let configuration = ARWorldTrackingConfiguration()
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) {
            configuration.sceneReconstruction = .mesh
            configuration.frameSemantics = .sceneDepth
        }
        if let format = ARWorldTrackingConfiguration.recommendedVideoFormatForHighResolutionFrameCapturing {
            configuration.videoFormat = format
        }
        view.session.run(configuration)
        do {
            try library.save(scan)
            try photos.start(view.session, savingTo: library.folder(for: scan))
            self.scan = scan
            phase = .scanning
        } catch {
            phase = .failed("This scan couldn’t be saved: \(error.localizedDescription)")
        }
    }

    func finish() {
        guard phase == .scanning, let scan else { return }
        self.scan = nil
        phase = .saving
        Task { await save(scan) }
    }

    private func save(_ scan: Scan) async {
        var scan = scan
        await photos.stop()
        let surfaces = view.session.currentFrame?.anchors.compactMap { $0 as? ARMeshAnchor } ?? []
        view.session.pause()
        scan.photoCount = photos.count
        do {
            try await MeshText.save(surfaces, to: library.folder(for: scan).appending(path: "mesh.obj"))
            scan.finishedAt = .now
            try library.save(scan)
            phase = .saved
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }
}
