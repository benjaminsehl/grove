import ARKit
import Observation
import OSLog
import RoomPlan

/// Scans rooms with RoomPlan. Each scan has its own coordinates, because RoomPlan starts them from zero every time.
@MainActor
@Observable
final class RoomScanner {
    private(set) var phase = ScanPhase.preparing
    /// Apple's scanning screen.
    private(set) var view: RoomCaptureView?
    let depthChecker = DepthChecker()
    let photos = PhotoRecorder()

    private let library: ScanLibrary
    private var scan: Scan?
    /// A room that didn't save, kept so the person can try again.
    private var unsaved: (scan: Scan, data: CapturedRoomData)?
    private var watchTask: Task<Void, Never>?
    private var capture: RoomCaptureEnd?

    init(library: ScanLibrary) {
        self.library = library
    }

    func start(_ place: Place) async {
        phase = .preparing
        guard await CameraAccess.isAllowed() else {
            phase = .failed(CameraAccess.refusal)
            return
        }
        guard !Task.isCancelled else { return }
        let depthCheck = await depthChecker.check()
        guard !Task.isCancelled else { return }
        let view = RoomCaptureView(frame: .zero)
        self.view = view
        await begin(Scan(place: place, depthCheck: depthCheck), in: view)
    }

    func finish() {
        guard phase == .scanning else { return }
        phase = .saving
        view?.captureSession.stop()
        watch(for: .seconds(20), "The phone didn’t hand over the room. Its photos are saved. Please scan it again.") {
            $0.scan == nil
        }
    }

    /// Turns the camera off.
    func closeCamera() {
        view?.captureSession.arSession.pause()
        view = nil
    }

    private func begin(_ scan: Scan, in view: RoomCaptureView) async {
        // RoomPlan can draw nothing but black if it starts before its view is on the screen.
        while view.window == nil || view.bounds.isEmpty {
            try? await Task.sleep(for: .milliseconds(50))
            guard self.view === view, !Task.isCancelled else { return }
        }
        unsaved = nil
        do {
            try library.save(scan)
            try photos.start(view.captureSession.arSession, savingTo: library.folder(for: scan))
        } catch {
            phase = .failed("This scan couldn’t be saved: \(error.localizedDescription)")
            return
        }
        let capture = RoomCaptureEnd { [weak self] data, error in
            Task { await self?.save(data, error: error) }
        }
        self.scan = scan
        self.capture = capture
        view.captureSession.delegate = capture
        view.captureSession.run(configuration: RoomCaptureSession.Configuration())
        phase = .scanning
        watch(for: .seconds(10), "The camera didn’t start. Close other apps that use it, then try again.") {
            $0.view?.captureSession.arSession.currentFrame != nil
        }
    }

    /// Ends the scan with a message if something the phone should do hasn't happened in time.
    private func watch(for time: Duration, _ problem: String, isDone: @escaping (RoomScanner) -> Bool) {
        watchTask?.cancel()
        watchTask = Task {
            try? await Task.sleep(for: time)
            guard !Task.isCancelled, !isDone(self) else { return }
            scan = nil
            await photos.stop()
            closeCamera()
            phase = .failed(problem)
        }
    }

    private func save(_ data: CapturedRoomData, error: (any Error)?) async {
        guard var scan else { return }
        self.scan = nil
        phase = .saving
        await photos.stop()
        scan.photoCount = photos.count
        scan.problem = error.map { String(describing: $0) }
        closeCamera()
        await saveFiles(scan, data)
    }

    /// Tries again to save a room that didn't save, from what the phone still remembers.
    func saveAgain() async {
        guard let unsaved else { return }
        phase = .saving
        await saveFiles(unsaved.scan, unsaved.data)
    }

    private func saveFiles(_ scan: Scan, _ data: CapturedRoomData) async {
        let result = await RoomFiles(folder: library.folder(for: scan)).save(data)
        var record = scan
        record.finishedAt = result.room == nil ? nil : .now
        let problems = [scan.problem].compactMap(\.self) + result.problems
        record.problem = problems.isEmpty ? nil : problems.joined(separator: "\n")
        do {
            try library.save(record)
        } catch {
            Logger.scanner.error("Scan record not saved: \(error)")
            record.finishedAt = nil
        }
        unsaved = record.finishedAt == nil ? (scan, data) : nil
        phase = unsaved == nil
            ? .saved : .failed("\(scan.place.room) didn’t save, but its photos did. Tap Save again before you leave.")
    }

    var canSaveAgain: Bool { unsaved != nil }
}

/// Hears from RoomPlan when a room is done.
nonisolated private final class RoomCaptureEnd: RoomCaptureSessionDelegate {
    private let onEnd: @Sendable (CapturedRoomData, (any Error)?) -> Void

    init(onEnd: @escaping @Sendable (CapturedRoomData, (any Error)?) -> Void) {
        self.onEnd = onEnd
    }

    func captureSession(
        _ session: RoomCaptureSession, didEndWith data: CapturedRoomData, error: (any Error)?
    ) {
        onEnd(data, error)
    }
}
