import Foundation
import Testing
@testable import Home

@MainActor
struct CameraTests {
    private let den = Camera(id: "den", name: "Den")
    private let now = Date(timeIntervalSince1970: 1_000_000)

    @Test func `cameras are read with their room, and named after their device when they only have a quality`() {
        let house = HouseBlueprint(registry: Fixtures.registry, states: Fixtures.states).house(from: Fixtures.states)
        #expect(house.cameras == [
            Camera(id: "camera.den", name: "Den", isReachable: true, video: "camera.den", room: "den"),
            Camera(id: "camera.deck_high", name: "Deck Doorbell", isReachable: false, room: "deck"),
        ])
        #expect(house.offlineDevices.contains(OfflineDevice(id: "camera.deck_high", name: "Deck Doorbell", place: "Camera")))
    }

    @Test func `a camera with its video apart is one camera, with quick pictures and that video`() {
        #expect(apart.house(from: apartStates).cameras == [
            Camera(id: "camera.shed_shed", name: "Shed", video: "camera.shed_live", room: "shed"),
            Camera(id: "camera.gate_live", name: "Gate", video: "camera.gate_live", room: "gate"),
        ])
        #expect(apart.entityIDs.filter { $0.hasPrefix("camera.shed") }.sorted() == ["camera.shed_live", "camera.shed_shed"])
    }

    @Test func `the pictures say whether such a camera answers, and it can lose only its video`() {
        var states = apartStates
        states["camera.shed_live"]?.state = "unavailable"
        #expect(apart.house(from: states).cameras.first == Camera(id: "camera.shed_shed", name: "Shed", room: "shed"))
        states = apartStates
        states["camera.shed_shed"]?.state = "unavailable"
        let house = apart.house(from: states)
        #expect(house.cameras.first?.isReachable == false)
        #expect(house.offlineDevices.map(\.id) == ["camera.shed_shed"])
    }

    @Test func `a camera from the settings file is only another way to a camera's video, and the first one tried`() {
        for name in ["Shed Camera Live", "Shed Camera Live Test", "shed live"] {
            var states = apartStates
            states["camera.quick"] = quickState(named: name)
            states["camera.stranger"] = EntityState(state: "idle", attributes: ["friendly_name": "Shed Camera"])
            let blueprint = apart(states)
            let cameras = blueprint.house(from: states).cameras
            #expect(cameras.map(\.name) == ["Shed", "Gate"], "\(name)")
            #expect(cameras.map(\.videos) == [["camera.quick", "camera.shed_live"], ["camera.gate_live"]], "\(name)")
            #expect(blueprint.entityIDs.contains("camera.quick") && !blueprint.entityIDs.contains("camera.stranger"))
            // Without it, the other video goes first.
            states["camera.quick"]?.state = "unavailable"
            #expect(blueprint.house(from: states).cameras.first?.videos == ["camera.shed_live"])
        }
    }

    @Test(arguments: [("Back Door", "shed"), ("Shed Camera", "gate"), ("Shed Camera", nil)])
    func `a camera with a new name, or in another room, keeps its videos`(name: String, room: String?) {
        for quick in ["Shed Camera Live Test", "Tool Shed Camera Live"] {
            var states = apartStates
            states["camera.quick"] = quickState(named: quick)
            let cameras = apart(states, still: name, in: room).house(from: states).cameras
            #expect(cameras.map(\.id) == ["camera.shed_shed", "camera.gate_live"])
            #expect(cameras.first?.name == name.replacing(" Camera", with: ""))
            // The room's own name helps only while the camera is there.
            let isFound = quick.hasPrefix("Shed") || room == "shed"
            #expect(cameras.first?.videos == (isFound ? ["camera.quick", "camera.shed_live"] : ["camera.shed_live"]))
        }
    }

    @Test func `a video stays on its own when it could belong to two cameras, or to one with video of its own`() {
        var states = apartStates
        states["camera.shed_shed"]?.attributes["supported_features"] = .number(2)
        #expect(apart(states, still: "Back Door", in: "shed").cameras.map(\.videos) == [
            ["camera.shed_shed"], ["camera.shed_live"], ["camera.gate_live"],
        ])
        states = apartStates
        states["camera.shelf"] = EntityState(state: "idle", attributes: [:])
        let shelf = Fixtures.entity("camera.shelf", name: "Shelf Camera", area: "shed")
        #expect(apart(states, still: "Back Door", in: "shed", with: [shelf]).cameras.map(\.name) == ["Back Door", "Shelf", "Shed", "Gate"])
    }

    @Test func `a house kept from before there was another video can still be read`() throws {
        let kept = Data(#"{"id": "den", "name": "Den", "isReachable": true, "video": "den"}"#.utf8)
        #expect(try JSONDecoder().decode(Camera.self, from: kept) == Camera(id: "den", name: "Den", video: "den"))
    }

    private var apart: HouseBlueprint { apart(apartStates) }

    private func quickState(named name: String) -> EntityState {
        EntityState(state: "idle", attributes: ["supported_features": .number(2), "friendly_name": .string(name)])
    }

    private func apart(
        _ states: [String: EntityState], still name: String = "Shed Camera", in room: String? = "shed",
        with others: [Registry.Entity] = []
    ) -> HouseBlueprint {
        HouseBlueprint(
            registry: Registry(floors: [], areas: [.init(area_id: "shed", name: "Tool Shed", floor_id: nil)], devices: [
                // As Home Assistant has them: only the names someone gave the devices are of use.
                .init(id: "video", name: "127_0_0_1", name_by_user: "Shed Camera Live", area_id: "shed"),
                .init(id: "hub", name: "Camera-Hub-1", name_by_user: name, area_id: room),
            ], entities: [
                Fixtures.entity("camera.shed_live", name: "", device: "video"),
                Registry.Entity(
                    entity_id: "camera.shed_shed", name: nil, original_name: "Camera-Hub-1", device_id: "hub",
                    area_id: nil, hidden_by: nil, entity_category: nil, platform: "homekit_controller"
                ),
                Fixtures.entity("camera.gate_live", name: "Gate Camera Live", area: "gate"),
            ] + others),
            states: states
        )
    }

    private let apartStates = [
        "camera.shed_live": EntityState(state: "idle", attributes: ["supported_features": .number(2)]),
        "camera.shed_shed": EntityState(state: "idle", attributes: ["supported_features": .number(0)]),
        "camera.gate_live": EntityState(state: "idle", attributes: ["supported_features": .number(2)]),
    ]

    @Test func `a camera's state is followed`() {
        let blueprint = HouseBlueprint(registry: Fixtures.registry, states: Fixtures.states)
        #expect(blueprint.entityIDs.contains("camera.den"))
    }

    @Test func `an old picture says when it is from, and a new one says nothing`() {
        let picture = CameraPicture(data: Data(), time: now)
        #expect(den.status(of: picture, at: now + 59) == nil)
        #expect(den.status(of: picture, at: now + 61)?.hasPrefix("Last picture") == true)
        #expect(den.status(of: nil, at: now) == "No picture yet")
        #expect(Camera(id: "den", name: "Den", isReachable: false).status(of: nil, at: now) == "Offline")
    }

    @Test func `every demo camera has a picture and a video`() async throws {
        let store = HouseStore(service: DemoHouseService())
        for camera in House.demo.cameras {
            let following = Task { await store.cameras.follow(camera, every: .seconds(60)) }
            try await eventually { store.cameras.latest[camera.id] != nil }
            following.cancel()
            for video in camera.videos { _ = try await store.cameras.url(of: video) }
            #expect(!camera.videos.isEmpty)
        }
    }

    @Test func `Home Assistant's answers are read, and an error ends them`() throws {
        func answer(_ json: String) throws -> DirectVideoAnswer? {
            try DirectVideoAnswer(JSONDecoder().decode(DirectVideoAnswer.Event.self, from: Data(json.utf8)))
        }
        #expect(try answer(#"{"type": "session", "session_id": "1"}"#) == nil)
        #expect(try answer(#"{"type": "answer", "answer": "v=0"}"#) == .description("v=0"))
        #expect(try answer(#"{"type": "candidate", "candidate": {"candidate": "one", "sdpMLineIndex": 0}}"#) == .route("one"))
        #expect(throws: HomeAssistantError.commandFailed("No video")) {
            try answer(#"{"type": "error", "code": "webrtc_offer_failed", "message": "No video"}"#)
        }
    }

    @Test func `a video that stops or fails is over, and so is one that never starts`() {
        #expect(end(of: [(.stopped, 1), (.waiting, 29)]) == nil, "it hasn't started yet")
        #expect(end(of: [(.stopped, 1), (.waiting, 29), (.waiting, 1)]) == 2)
        #expect(end(of: [(.playing, 1), (.waiting, 20), (.playing, 1), (.waiting, 20)]) == nil, "a gap can pass")
        #expect(end(of: [(.playing, 1), (.waiting, 26)]) == 1, "it can take less time to go on than to start")
        #expect(end(of: [(.playing, 1), (.stopped, 1)]) == 1)
        #expect(end(of: [(.failed, 1)]) == 0)
    }

    /// Which look ends the video, each after some seconds.
    private func end(of looks: [(VideoPatience.Look, Int)]) -> Int? {
        var patience = VideoPatience(start: .seconds(30), gap: .seconds(25))
        return looks.firstIndex { patience.isOver($0.0, after: .seconds($0.1)) }
    }
}
