import Foundation
import Testing
@testable import Home

@MainActor
struct CameraHistoryTests {
    private let now = Date(timeIntervalSince1970: 1_000_000)
    private let utc = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    @Test func `without a recorder there is nothing to show`() async throws {
        let service = StubHouseService(.confirms)
        #expect(try await service.recordings() == Recordings())
        await #expect(throws: HomeAssistantError.notConnected) {
            try await service.recording(from: "den", during: DateInterval(start: now, duration: 30))
        }
    }

    @Test func `every demo camera has recordings, events in order and a clip`() async throws {
        let store = HouseStore(service: DemoHouseService())
        let following = Task { await store.history.follow() }
        try await eventually { !store.history.recordings.events.isEmpty }
        following.cancel()
        let recordings = store.history.recordings
        #expect(recordings.events.map(\.time.start) == recordings.events.map(\.time.start).sorted())
        #expect(Set(recordings.events.map(\.id)).count == recordings.events.count)
        for camera in House.demo.cameras {
            #expect(recordings.starts[camera.id] != nil)
            let event = try #require(recordings.events(on: camera.id).first)
            _ = try await store.history.clip(from: camera, during: event.time).file()
        }
    }

    @Test func `a camera that is only live keeps its past, up to when that was chosen`() async throws {
        let store = HouseStore(service: DemoHouseService())
        await store.history.load()
        #expect(store.history.recordings.modes["porch.camera"] == .sound)
        let start = store.history.recordings.starts["porch.camera"]
        try await store.history.record("porch.camera", as: .live)
        let recordings = store.history.recordings, later = Date.now + 3600
        #expect(recordings.modes["porch.camera"] == .live)
        #expect(recordings.starts["porch.camera"] == start)
        #expect(recordings.end(of: "porch.camera", at: later) < later)
        #expect(recordings.end(of: nil, at: later) == later)
        try await store.history.record("porch.camera", as: .picture)
        #expect(store.history.recordings.end(of: "porch.camera", at: later) == later)
    }

    @Test func `the steps go from event to event, and back to the start of the one on screen`() {
        let events = [100.0, 200].map { start in
            CameraEvent(id: "\(start)", camera: "den", kind: .person, time: DateInterval(start: now + start, duration: 30))
        }
        // Events open three seconds early.
        #expect(events.next(after: now)?.id == "100.0")
        #expect(events.next(after: now + 97)?.id == "200.0")
        #expect(events.next(after: now + 197) == nil)
        #expect(events.previous(before: now + 197)?.id == "100.0")
        #expect(events.previous(before: now + 220)?.id == "200.0")
        #expect(events.previous(before: now + 97) == nil)
        #expect(events.event(at: now + 110)?.id == "100.0")
        #expect(events.event(at: now + 150) == nil)
        #expect(events.event(at: now + 197)?.id == "200.0")
    }

    @Test func `the moment on screen is in the middle, and earlier is to its left`() {
        let scale = TimelineScale(middle: now, width: 400, secondsPerPoint: 15)
        #expect(scale.position(of: now) == 200)
        #expect(scale.position(of: now - 600) == 160)
    }

    @Test(arguments: [(0.1, 10.0), (1.0, 300.0), (15.0, 1800.0), (240.0, 21_600.0)])
    func `marks are at round times with room between them`(secondsPerPoint: Double, step: TimeInterval) {
        let marks = TimelineScale(middle: now, width: 400, secondsPerPoint: secondsPerPoint).marks(in: utc)
        #expect(marks.count > 1)
        #expect(marks.allSatisfy { $0.timeIntervalSince1970.truncatingRemainder(dividingBy: step) == 0 })
        #expect(zip(marks, marks.dropFirst()).allSatisfy { $1.timeIntervalSince($0) == step })
    }

    @Test func `a filmstrip's pictures touch, and stay the same while it moves`() {
        let recorded = now - 86_400 ... now
        let pictures = TimelineScale(middle: now - 3600, width: 400, secondsPerPoint: 3).pictures(about: 60, within: recorded)
        #expect((60...120).contains(pictures.width))
        #expect(zip(pictures.moments, pictures.moments.dropFirst()).allSatisfy { $1.timeIntervalSince($0) == pictures.width * 3 })
        let moved = TimelineScale(middle: now - 3590, width: 400, secondsPerPoint: 3).pictures(about: 60, within: recorded)
        #expect(moved.moments.filter(pictures.moments.contains).count >= pictures.moments.count - 1)
    }

    @Test func `the strip never zooms past its limits`() {
        #expect(TimelineScale.limited(0.001) == 0.1)
        #expect(TimelineScale.limited(9000) == 240)
        #expect(TimelineScale.limited(24) == 24)
    }

    @Test func `the demo has a preview of every moment`() async throws {
        let store = HouseStore(service: DemoHouseService())
        let camera = try #require(House.demo.cameras.first), moment = Date.now - 3600
        let film = try #require(await store.history.film(from: camera.id, at: moment))
        #expect(film.time.contains(moment))
    }

    @Test func `a chosen moment shows, and one as good as now is live`() {
        let video = PastVideo()
        video.show(.now - 60)
        #expect(video.position != nil)
        video.show(.now - 5)
        #expect(video.position == nil)
        #expect(video.choice == 2)
    }

    @Test func `recorded video moves on from the chosen moment`() async throws {
        let store = HouseStore(service: DemoHouseService())
        let camera = try #require(House.demo.cameras.first)
        let video = PastVideo()
        let start = Date.now - 3600
        video.show(start)
        let playing = Task { await video.play(camera.id, from: store.history) }
        defer { playing.cancel() }
        try await eventually { video.isShowing }
        #expect(!video.isMissing)
        #expect(try #require(video.position) >= start)
    }

    @Test func `a finger moves the moment at once, and it stays when let go`() {
        let video = PastVideo()
        video.scrub(to: .now - 600)
        video.scrub(to: .now - 900)
        #expect(video.isScrubbing)
        #expect(video.choice == 1)
        video.show(video.position)
        #expect(!video.isScrubbing)
        #expect(video.position != nil)
    }
}
