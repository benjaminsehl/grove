import Foundation
import Testing
@testable import Home

/// Runs the real connection against a pretend server on this machine.
@Suite(.timeLimit(.minutes(1)))
struct HomeAssistantServiceTests {
    @Test func `it signs in, reads the house, follows changes and sends commands`() async throws {
        let fake = try FakeHomeAssistant()
        let service = HomeAssistantService(server: try await server(for: fake))
        var houses = service.houses().makeAsyncIterator()

        let first = try #require(try await houses.next())
        #expect(first.room("den")?.lights.first?.state == .on(brightness: 0.2))

        await fake.report("light.den", state: "off")
        let second = try #require(try await houses.next())
        #expect(second.room("den")?.lights.first?.state == .off)

        try await service.perform(.dim(["light.den"], to: 0.4))
        let call = try #require(await fake.serviceCalls.first)
        #expect(call["domain"] == "light")
        #expect(call["service_data"] == .object(["brightness_pct": .number(40)]))
        #expect(call["target"] == .object(["entity_id": .strings(["light.den"])]))
    }

    @Test func `hanging up ends the houses on purpose`() async throws {
        let service = HomeAssistantService(server: try await server(for: try FakeHomeAssistant()))
        var houses = service.houses().makeAsyncIterator()
        _ = try await houses.next()
        await service.hangUp()
        do {
            while try await houses.next() != nil {}
            Issue.record("The houses ended without a reason")
        } catch {
            #expect(error is CancellationError)
        }
    }

    @Test func `album covers come from the address that answered`() async throws {
        let away = "127.0.0.1:\(try await FakeHomeAssistant().start())"
        let server = try #require(Server(address: "127.0.0.1:1", awayAddress: away, token: FakeHomeAssistant.token))
        var houses = HomeAssistantService(server: server).houses().makeAsyncIterator()
        let den = try await houses.next()?.players.first { $0.id == "media_player.den" }
        #expect(den?.artwork?.absoluteString == "http://\(away)/api/cover/den?token=t&cache=1")
    }

    @Test func `it reads what a heater measured, and when it couldn't be reached`() async throws {
        let service = HomeAssistantService(server: try await server(for: try FakeHomeAssistant()))
        var houses = service.houses().makeAsyncIterator()
        _ = try await houses.next()
        #expect(try await service.temperatures(of: "climate.bath_floor", since: .distantPast) == [
            TemperatureReading(time: Date(timeIntervalSince1970: 1000), degrees: 20.5),
            TemperatureReading(time: Date(timeIntervalSince1970: 2000.5), degrees: nil),
            TemperatureReading(time: Date(timeIntervalSince1970: 3000), degrees: 21),
        ])
        #expect(try await service.temperatures(of: "climate.unknown", since: .distantPast).isEmpty)
    }

    @Test func `a camera's video comes from the address that answered`() async throws {
        let address = "127.0.0.1:\(try await FakeHomeAssistant().start())"
        let server = try #require(Server(address: address, token: FakeHomeAssistant.token))
        let service = HomeAssistantService(server: server)
        await #expect(throws: HomeAssistantError.notConnected) { try await service.video(from: "camera.den") }
        var houses = service.houses().makeAsyncIterator()
        _ = try await houses.next()
        let video = try await service.video(from: "camera.den")
        #expect(video.absoluteString == "http://\(address)/api/hls/camera.den/master_playlist.m3u8")
    }

    @Test func `direct video is answered, and ends when nobody listens any more`() async throws {
        let fake = try FakeHomeAssistant()
        let service = HomeAssistantService(server: try await server(for: fake))
        var houses = service.houses().makeAsyncIterator()
        _ = try await houses.next()
        let answers = try await service.directVideo(from: "camera.den", for: "v=0")
        var heard: [DirectVideoAnswer] = []
        for try await answer in answers {
            heard.append(answer)
            if heard.count == 2 { break }
        }
        #expect(heard == [.description("v=0"), .route("candidate:1 1 udp 1 192.0.2.2 5000 typ host")])
        let listening = Task { for try await _ in answers {} }
        listening.cancel()
        try await eventually { await fake.ended.count == 1 }
    }

    @Test func `favorites and theatre scenes are kept in Home Assistant`() async throws {
        let service = HomeAssistantService(server: try await server(for: try FakeHomeAssistant()))
        var houses = service.houses().makeAsyncIterator()
        _ = try await houses.next()
        #expect(try await service.canEditMediaSettings())
        #expect(try await service.mediaSettings() == MediaSettings())
        var settings = MediaSettings.demo
        settings.save(TheatreScene(kind: .xbox, source: "Xbox", usesStreamer: false, usesProjector: true, lights: ["a": 0.3]))
        try await service.save(settings)
        #expect(try await service.mediaSettings() == settings)
    }

    @Test func `the alarm is only asked with its code`() async throws {
        let fake = try FakeHomeAssistant()
        let service = HomeAssistantService(server: try await server(for: fake))
        var houses = service.houses().makeAsyncIterator()
        _ = try await houses.next()
        await #expect(throws: HomeAssistantError.self) { try await service.perform(.arm("alarm_control_panel.alarm")) }
        await fake.keep(.object(["code": "2468"]), as: HomeAssistantService.alarmKey)
        try await service.perform(.arm("alarm_control_panel.alarm"))
        let calls = await fake.serviceCalls
        #expect(calls.map { $0["service"] } == ["alarm_arm_away"])
        #expect(calls.first?["service_data"] == .object(["code": "2468"]))
    }

    @Test func `a house without a recorder has no recordings`() async throws {
        let service = HomeAssistantService(server: try await server(for: try FakeHomeAssistant()))
        var houses = service.houses().makeAsyncIterator()
        _ = try await houses.next()
        #expect(try await service.recordings() == Recordings())
    }

    @Test func `a dropped connection ends the stream with an error`() async throws {
        let fake = try FakeHomeAssistant()
        var houses = HomeAssistantService(server: try await server(for: fake)).houses().makeAsyncIterator()
        _ = try await houses.next()
        await fake.drop()
        await #expect(throws: (any Error).self) { try await houses.next() }
    }

    @Test func `a wrong token is reported as refused`() async throws {
        let fake = try FakeHomeAssistant()
        let server = try await server(for: fake, token: "wrong")
        await #expect(throws: HomeAssistantError.tokenRefused) { _ = try await HomeAssistantSocket.open(server) }
    }

    @Test func `the away address is used when the one at home doesn't answer`() async throws {
        let away = "127.0.0.1:\(try await FakeHomeAssistant().start())"
        let server = try #require(Server(address: "127.0.0.1:1", awayAddress: away, token: FakeHomeAssistant.token))
        var houses = HomeAssistantService(server: server).houses().makeAsyncIterator()
        #expect(try await houses.next()?.room("den") != nil)
    }

    @Test func `a connection that stops answering is closed`() async throws {
        let fake = try FakeHomeAssistant()
        let socket = try await HomeAssistantSocket.open(try await server(for: fake))
        try await socket.run(["type": "ping"])
        await fake.fallSilent()
        await socket.keepAlive(every: .milliseconds(10), patience: .milliseconds(100))
        await #expect(throws: (any Error).self) { try await socket.run(["type": "ping"]) }
    }

    @Test func `commands fail plainly when nothing is connected`() async throws {
        let server = try #require(Server(address: "localhost", token: "t"))
        await #expect(throws: HomeAssistantError.notConnected) {
            try await HomeAssistantService(server: server).perform(.run("scene.bedtime"))
        }
    }

    private func server(for fake: FakeHomeAssistant, token: String = FakeHomeAssistant.token) async throws -> Server {
        try #require(Server(address: "127.0.0.1:\(try await fake.start())", token: token))
    }
}
