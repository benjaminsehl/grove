/// A house that was read before. Only its lights are read again, which keeps a widget fast and within the little
/// memory it gets: the full list of devices runs to megabytes.
struct KnownHouse: HouseReading {
    let house: House

    var entityIDs: [String] { house.lights.map(\.id) }

    func house(from states: [String: EntityState]) -> House {
        let lights = entityIDs.map { ($0, DeviceState.light(states[$0]?.lightState ?? .unreachable)) }
        return house.setting(Dictionary(lights) { first, _ in first })
    }
}
