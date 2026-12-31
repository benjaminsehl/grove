/// A short connection to the house, for widgets and controls, which run for a moment and then stop.
struct HouseVisit: Sendable {
    let service: any HouseService
    var patience = Duration.seconds(8)
    /// How long lights get to change after a scene, which doesn't say what it will do.
    var settling = Duration.seconds(1)

    /// The house now.
    func house() async throws -> House {
        try await perform { _ in nil }
    }

    /// Decides what to do from the house as it is now, does it, and returns once the house confirms it.
    @discardableResult
    func perform(_ command: @escaping @Sendable (House) -> HouseCommand?) async throws -> House {
        let (results, result) = AsyncThrowingStream<House, any Error>.makeStream()
        let work = Task {
            do {
                try await finish(command, result)
                result.finish()
            } catch {
                result.finish(throwing: error)
            }
        }
        let timeout = Task {
            try await Task.sleep(for: patience)
            result.finish(throwing: HomeAssistantError.notConnected)
        }
        defer {
            work.cancel()
            timeout.cancel()
        }
        var latest: House?
        for try await house in results { latest = house }
        guard let latest else { throw HomeAssistantError.notConnected }
        return latest
    }

    private func finish(
        _ command: (House) -> HouseCommand?, _ result: AsyncThrowingStream<House, any Error>.Continuation
    ) async throws {
        var expected: [String: DeviceState]?
        var isScene = false
        for try await house in service.houses() {
            if expected == nil {
                let command = command(house)
                if let command { try await service.perform(command) }
                expected = command?.expectedStates ?? [:]
                if case .run = command {
                    isScene = true
                    Task {
                        try await Task.sleep(for: settling)
                        result.finish()
                    }
                }
            }
            if let expected, expected.allSatisfy({ house.confirms($0.value, for: $0.key) }) {
                result.yield(house)
                if !isScene { return }
            }
        }
        if !isScene { throw HomeAssistantError.notConnected }
    }
}
