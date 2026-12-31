import Foundation
import WatchConnectivity

/// The house as the iPhone app sees it. A Watch app can't keep its own connection to Home Assistant open.
actor PhoneHouseService: HouseService {
    private let phone: PhoneSession
    private var listener: AsyncThrowingStream<House, any Error>.Continuation?

    init(phone: PhoneSession) {
        self.phone = phone
    }

    nonisolated func houses() -> AsyncThrowingStream<House, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task { await follow(continuation) }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func perform(_ command: HouseCommand) async throws {
        listener?.yield(try await house(after: .perform(command)))
    }

    func picture(from id: Camera.ID) async throws -> Data { try await picture(.picture(id)) }
    func artwork(at url: URL) async throws -> Data { try await picture(.artwork(url)) }

    func mediaSettings() async throws -> MediaSettings {
        guard case .mediaSettings(let settings) = try await ask(.mediaSettings) else { throw HomeAssistantError.unexpectedMessage }
        return settings
    }

    /// Asks again every two seconds, which also keeps the iPhone app awake while the Watch app is open.
    private func follow(_ continuation: AsyncThrowingStream<House, any Error>.Continuation) async {
        listener = continuation
        do {
            while !Task.isCancelled {
                continuation.yield(try await house(after: .house))
                try await Task.sleep(for: .seconds(2))
            }
            continuation.finish()
        } catch {
            continuation.finish(throwing: error)
        }
    }

    private func house(after request: WatchRequest) async throws -> House {
        guard case .house(let house) = try await ask(request) else { throw HomeAssistantError.unexpectedMessage }
        return house
    }

    private func picture(_ request: WatchRequest) async throws -> Data {
        guard case .picture(let data) = try await ask(request) else { throw HomeAssistantError.unexpectedMessage }
        return data
    }

    private func ask(_ request: WatchRequest) async throws -> WatchReply {
        let answer = try await phone.send(WatchMessage.pack(request))
        let reply = try WatchMessage.unpack(WatchReply.self, from: answer)
        switch reply {
        case .house, .picture, .mediaSettings: return reply
        case .failed: throw HomeAssistantError.notConnected
        case .tokenRefused: throw HomeAssistantError.tokenRefused
        }
    }
}
