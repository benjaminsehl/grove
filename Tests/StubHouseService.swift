@testable import Home

/// A house whose answers the test decides.
actor StubHouseService: HouseService {
    enum Behavior {
        case confirms, ignores, fails
    }

    private let behavior: Behavior
    private var house: House
    private let stream: AsyncThrowingStream<House, any Error>
    private let continuation: AsyncThrowingStream<House, any Error>.Continuation
    private(set) var settings = MediaSettings()
    private(set) var commands: [HouseCommand] = []

    init(_ behavior: Behavior, house: House = .demo) {
        self.behavior = behavior
        self.house = house
        (stream, continuation) = AsyncThrowingStream.makeStream()
        continuation.yield(house)
    }

    /// News from the house that isn't an answer to a command.
    func report(_ command: HouseCommand) {
        house = house.setting(command.expectedStates)
        continuation.yield(house)
    }

    func report(_ change: @Sendable (inout House) -> Void) {
        change(&house)
        continuation.yield(house)
    }

    nonisolated func houses() -> AsyncThrowingStream<House, any Error> { stream }

    func mediaSettings() async throws -> MediaSettings { settings }

    func save(_ settings: MediaSettings) async throws {
        if behavior == .fails { throw HomeAssistantError.notConnected }
        self.settings = settings
    }

    func perform(_ command: HouseCommand) async throws {
        commands.append(command)
        switch behavior {
        case .confirms:
            house = house.setting(command.expectedStates)
            continuation.yield(house)
        case .ignores: break
        case .fails: throw HomeAssistantError.notConnected
        }
    }
}
