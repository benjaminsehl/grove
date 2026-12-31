import Foundation
import Observation

/// The house as the screens see it: the last confirmed state, plus changes still on their way.
@MainActor
@Observable
final class HouseStore {
    enum Status {
        case connecting, live, offline, refused
    }

    private(set) var status = Status.connecting
    var notice: String?
    let shelf: MediaShelf
    let cameras: CameraPictures
    let history: CameraHistory
    let starting = MediaStart()
    /// Nil in a pretend house, which plays everything itself.
    @ObservationIgnored weak var receiverMusic: (any ReceiverMusic)?
    /// Reads the car again after a change to it.
    @ObservationIgnored var carCheck: Task<Void, Never>?

    private(set) var confirmed: House?
    private var pending: [String: PendingChange] = [:]
    /// What lights show while a finger moves them, whatever the house reports in the meantime.
    private var held: [String: PendingChange] = [:]
    private let service: any HouseService
    private let archive: HouseArchive?
    let responseTimeout: Duration

    init(service: any HouseService, archive: HouseArchive? = nil, responseTimeout: Duration = .seconds(5)) {
        self.service = service
        shelf = MediaShelf(service: service)
        cameras = CameraPictures(service: service)
        history = CameraHistory(service: service)
        self.archive = archive
        self.responseTimeout = responseTimeout
        confirmed = archive?.load()
    }

    var house: House? {
        confirmed?.setting(pending.merging(held) { $1 }.mapValues(\.target))
    }

    func isPending(_ id: String) -> Bool {
        pending[id] != nil && held[id] == nil
    }

    /// Whether a TV, receiver or projector is on its way on or off.
    func isSwitching(_ id: String) -> Bool {
        switch pending[id]?.target {
        case .media(.power), .projector: true
        default: false
        }
    }

    /// Follows the house until cancelled, reconnecting whenever the connection drops.
    func run() async {
        defer { confirmed.map { archive?.save($0) } }
        status = .connecting
        while !Task.isCancelled {
            do {
                for try await house in service.houses() {
                    confirm(house)
                }
                status = .offline
            } catch HomeAssistantError.tokenRefused {
                status = .refused
                return
            } catch is CancellationError {
                // Ended on purpose, so it isn't offline.
                continue
            } catch {
                status = .offline
            }
            try? await Task.sleep(for: .seconds(2))
        }
    }

    /// What a heater measured since then, oldest first.
    func temperatures(of id: Climate.ID, since start: Date) async throws -> [TemperatureReading] {
        try await service.temperatures(of: id, since: start)
    }

    /// The cover of a song or playlist, for a device that can't get it by itself.
    func artwork(at url: URL) async throws -> Data {
        try await service.artwork(at: url)
    }

    func place() async throws -> HousePlace {
        try await service.place()
    }

    /// How it was outside since then, and will be for a day or two.
    func outside(since start: Date) async throws -> OutsideHours {
        try await service.outside(since: start)
    }

    /// Returns once Home Assistant has the plan.
    func save(_ plan: HeatingPlan, for climate: Climate, isFollowed: Bool = true) async throws {
        try await service.save(plan, for: climate, isFollowed: isFollowed)
    }

    func set(_ change: MediaChange, on player: MediaPlayer) {
        if change == .power(true), let starter = player.starter {
            send(.start(player.id, through: starter))
        } else {
            send(.setMedia(player.id, change))
        }
    }

    /// One that is still starting has already been asked.
    func run(_ scene: HouseScene) {
        guard scene.isRunning != true else { return }
        send(.run(scene.id))
    }

    func dismissNotice() {
        notice = nil
    }

    /// Shows the change at once, then puts it back if the house doesn't confirm it in time. Quietly leaves it to the caller
    /// to say so.
    func perform(_ command: HouseCommand, quietly: Bool = false) async {
        let change = UUID()
        letGo(of: command.expectedStates.keys)
        await deliver(command, as: change, quietly: quietly)
        await waitForAnswer(to: change, isSlow: command.isSlow)
    }

    /// Shows a step of a drag without waiting for the house.
    func hold(_ command: HouseCommand, as drag: UUID) {
        for (id, target) in command.expectedStates { held[id] = PendingChange(change: drag, target: target) }
    }

    /// Asks for a step of a drag. If it fails, the end of the drag says so.
    func follow(_ command: HouseCommand) async {
        try? await service.perform(command)
    }

    /// Asks for where a drag ended, unless something else has changed the lights since. Reports of its earlier
    /// steps can still be on their way, so the lights stay as the finger left them for a moment.
    func finish(_ command: HouseCommand, as drag: UUID) async {
        guard held.values.contains(where: { $0.change == drag }) else { return }
        hold(command, as: drag)
        await deliver(command, as: drag)
        try? await Task.sleep(for: responseTimeout / 5)
        held = held.filter { $0.value.change != drag }
        settle()
        await waitForAnswer(to: drag, isSlow: command.isSlow)
    }

    /// Sends each command once the one before it is done. One that fails doesn't hold up the rest.
    func perform(inOrder commands: [HouseCommand]) async {
        for command in commands {
            let change = UUID()
            letGo(of: command.expectedStates.keys)
            await deliver(command, as: change)
            Task { await waitForAnswer(to: change, isSlow: command.isSlow) }
        }
    }

    /// Another command takes over from a finger that held these lights.
    private func letGo(of ids: some Collection<String>) {
        for id in ids { held[id] = nil }
    }

    private func deliver(_ command: HouseCommand, as change: UUID, quietly: Bool = false) async {
        for (id, target) in command.expectedStates {
            pending[id] = PendingChange(change: change, target: target, isQuiet: quietly)
        }
        do {
            try await service.perform(command)
            settle()
        } catch {
            abandon(change, because: "couldn’t be changed")
            switch command {
            case .run: notice = "That scene couldn’t run"
            case .next, .previous: notice = "The song couldn’t be changed"
            case .seek: notice = "The song couldn’t be moved"
            case .play: notice = "The speakers couldn’t play that"
            case .press, .togglePlaying, .stepVolume: notice = "The remote couldn’t be reached"
            case .open, .openApp, .launch: notice = "That couldn’t be opened"
            case .setCar(_, let change, _) where !change.hasResult: notice = "The car couldn’t be reached"
            default: break
            }
        }
    }

    private func waitForAnswer(to change: UUID, isSlow: Bool) async {
        guard pending.values.contains(where: { $0.change == change }) else { return }
        try? await Task.sleep(for: responseTimeout * (isSlow ? 4 : 1))
        abandon(change, because: "didn’t respond")
    }

    /// Waits as long as a slow device gets for the house itself to say so.
    func waitForHouse(patience: Int = 4, until condition: (House) -> Bool) async -> Bool {
        let deadline = ContinuousClock.now + responseTimeout * patience
        while ContinuousClock.now < deadline, !Task.isCancelled {
            if let confirmed, condition(confirmed) { return true }
            try? await Task.sleep(for: responseTimeout / 20)
        }
        return false
    }

    func send(_ command: HouseCommand) {
        Task { await perform(command) }
    }

    private func confirm(_ house: House) {
        confirmed = house
        status = .live
        settle()
    }

    /// Drops the pending changes that the house has confirmed. A held light has to confirm once it is let go.
    private func settle() {
        guard let confirmed else { return }
        pending = pending.filter { held[$0.key] != nil || !confirmed.confirms($0.value.target, for: $0.key) }
    }

    private func abandon(_ change: UUID, because reason: String) {
        held = held.filter { $0.value.change != change }
        let abandoned = pending.filter { $0.value.change == change }
        guard !abandoned.isEmpty else { return }
        let names = abandoned.keys.compactMap { confirmed?.name(of: $0) }
        pending = pending.filter { $0.value.change != change }
        guard !abandoned.values.contains(where: \.isQuiet) else { return }
        notice = names.count == 1 ? "\(names[0]) \(reason)" : "\(names.count) devices \(reason)"
    }
}

extension HouseStore {
    /// Reads the whole house once more, after a device was added, moved, renamed or removed.
    func readAgain() async {
        await service.hangUp()
    }
}
