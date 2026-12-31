import AppIntents
import WidgetKit

struct RoomControlProvider: AppIntentControlValueProvider {
    func previewValue(configuration: ChooseRoom) -> RoomSwitch {
        guard let room = configuration.room else { return RoomSwitch() }
        return RoomSwitch(id: room.id, name: room.name)
    }

    /// Throws when the house can't be reached, and the control keeps what it last showed.
    func currentValue(configuration: ChooseRoom) async throws -> RoomSwitch {
        guard let chosen = configuration.room else { return RoomSwitch() }
        let isLit = try await WidgetHouse().current().room(chosen.id)?.isLit ?? false
        return RoomSwitch(id: chosen.id, name: chosen.name, isLit: isLit)
    }
}
