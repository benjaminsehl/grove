import Foundation
import Testing
@testable import Home

struct HouseRelayTests {
    private let command = HouseCommand.dim(["kitchen.pendants"], to: 0.2)

    @Test func givesTheWatchTheHouse() async {
        #expect(await HouseRelay(service: DemoHouseService()).answer(.house) == .house(.demo))
    }

    @Test func passesOnWhatTheWatchAsksFor() async throws {
        let service = DemoHouseService()
        let relay = HouseRelay(service: service)
        _ = await relay.answer(.perform(command))
        try await eventually { await relay.answer(.house) == .house(House.demo.setting(command.expectedStates)) }
    }

    @Test func saysWhenTheHouseCouldNotDoIt() async {
        #expect(await HouseRelay(service: StubHouseService(.fails)).answer(.perform(command)) == .failed)
    }

    @Test func connectsAgainAfterClosing() async {
        let relay = HouseRelay(service: DemoHouseService())
        _ = await relay.answer(.house)
        await relay.close()
        #expect(await relay.answer(.house) == .house(.demo))
    }

    @Test func makesPicturesSmallEnoughToSend() async throws {
        let relay = HouseRelay(service: DemoHouseService())
        guard case .picture(let picture) = await relay.answer(.picture("porch.camera")) else {
            Issue.record("There was no picture")
            return
        }
        #expect(picture.count <= WatchPicture.limit)
        #expect(try WatchMessage.pack(WatchReply.picture(picture)).count < 64_000)
        #expect(await relay.answer(.picture("no.camera")) == .failed)
    }

    @Test func givesTheWatchCoversAndFavorites() async throws {
        let relay = HouseRelay(service: DemoHouseService())
        #expect(await relay.answer(.mediaSettings) == .mediaSettings(.demo))
        let cover = try #require(MediaSettings.demo.favorites.first?.music.artwork)
        guard case .picture = await relay.answer(.artwork(cover)) else {
            Issue.record("There was no cover")
            return
        }
    }

    @Test func messagesSurviveTheTripAndStaySmall() throws {
        let request = WatchRequest.perform(command)
        #expect(try WatchMessage.unpack(WatchRequest.self, from: WatchMessage.pack(request)) == request)
        let reply = try WatchMessage.pack(WatchReply.house(.demo))
        #expect(try WatchMessage.unpack(WatchReply.self, from: reply) == .house(.demo))
        #expect(reply.count < 8_000)
    }
}
