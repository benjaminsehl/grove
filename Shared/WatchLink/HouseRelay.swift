import Foundation

/// Answers the Watch from the iPhone. It connects at the first request and stays connected until `close`.
actor HouseRelay {
    private let service: any HouseService
    private let patience: Duration
    private var house: House?
    private var failure: (any Error)?
    private var following: Task<Void, Never>?

    init(service: any HouseService, patience: Duration = .seconds(8)) {
        self.service = service
        self.patience = patience
    }

    func answer(_ request: WatchRequest) async -> WatchReply {
        do {
            try await connect()
            return try await reply(to: request)
        } catch HomeAssistantError.tokenRefused {
            return .tokenRefused
        } catch {
            return .failed
        }
    }

    private func reply(to request: WatchRequest) async throws -> WatchReply {
        switch request {
        case .perform(let command):
            try await service.perform(command)
            return house.map(WatchReply.house) ?? .failed
        case .house: return house.map(WatchReply.house) ?? .failed
        // Wide enough for the largest Watch when the picture fills its height.
        case .picture(let id): return picture(try await service.picture(from: id), side: 720)
        case .artwork(let url): return picture(try await service.artwork(at: url), side: 240)
        case .mediaSettings: return .mediaSettings(try await service.mediaSettings())
        }
    }

    private func picture(_ data: Data, side: Int) -> WatchReply {
        WatchPicture.shrink(data, to: side).map(WatchReply.picture) ?? .failed
    }

    func close() {
        following?.cancel()
        following = nil
        house = nil
        failure = nil
    }

    /// Returns once the house is known.
    private func connect() async throws {
        if failure != nil { close() }
        if following == nil { following = Task { await follow() } }
        let deadline = ContinuousClock.now + patience
        while house == nil {
            if let failure { throw failure }
            if ContinuousClock.now > deadline {
                close()
                throw HomeAssistantError.notConnected
            }
            try await Task.sleep(for: .milliseconds(20))
        }
    }

    private func follow() async {
        do {
            for try await house in service.houses() where !Task.isCancelled {
                self.house = house
            }
            throw HomeAssistantError.notConnected
        } catch {
            guard !Task.isCancelled else { return }
            house = nil
            failure = error
        }
    }
}
