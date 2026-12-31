import Observation

/// The devices as the screens see them.
@MainActor
@Observable
final class Devices {
    private(set) var list = DeviceList()
    private(set) var isLoaded = false
    var problem: String?
    /// Goes up with every change, so that the house can be read again.
    private(set) var changes = 0

    let service: any DeviceService

    init(service: any DeviceService) {
        self.service = service
    }

    /// Shows them, and what is found from now on, until cancelled.
    func follow() async {
        await load()
        for await _ in service.news() { await load() }
    }

    func load() async {
        do {
            list = try await service.list()
            isLoaded = true
            problem = nil
        } catch {
            // Leaving the page isn't a problem.
            if !Task.isCancelled { problem = error.localizedDescription }
        }
    }

    func rename(_ device: HomeDevice, to name: String) async {
        guard !name.isEmpty, name != device.name else { return }
        await change { try await $0.rename(device, to: name) }
    }

    func move(_ device: HomeDevice, to room: DeviceRoom.ID) async {
        guard room != device.room else { return }
        await change { try await $0.move(device, to: room) }
    }

    func retry(_ device: HomeDevice) async {
        await change { try await $0.retry(device) }
    }

    /// Returns whether it is gone.
    func remove(_ device: HomeDevice) async -> Bool {
        await change { try await $0.remove(device) }
    }

    func hide(_ found: FoundDevice) async {
        await change { try await $0.hide(found) }
    }

    /// After a setup, which changes the house by itself.
    func setupEnded() async {
        changes += 1
        await load()
    }

    @discardableResult
    private func change(_ work: (any DeviceService) async throws -> Void) async -> Bool {
        do {
            try await work(service)
            changes += 1
            await load()
            return true
        } catch {
            // Reading them again would take the message away.
            problem = error.localizedDescription
            return false
        }
    }
}
