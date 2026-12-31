/// The few controls that the Home screen's drawer has beside the scenes.
struct HouseControls: Equatable, Sendable {
    /// Rooms that need another way in than the house's picture.
    var rooms: [Room] = []
    var doors: [Door] = []
    var alarm: Alarm?
    var car: Car?
    /// Only the ones with something to say.
    var appliances: [Appliance] = []
}

extension House {
    /// - Parameter hidden: the rooms that can't be tapped in the house.
    func controls(for hidden: [Room]) -> HouseControls {
        HouseControls(
            rooms: hidden.filter { !$0.lights.isEmpty }, doors: doors, alarm: alarm, car: car, appliances: appliances.filter { !$0.isIdle }
        )
    }
}
