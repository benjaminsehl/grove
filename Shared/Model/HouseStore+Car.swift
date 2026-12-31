extension HouseStore {
    /// Home Assistant wakes the car first when it sleeps, which takes up to half a minute. It then believes that the car
    /// did as it was told, so a moment later it is asked to look.
    func set(_ change: CarChange, on car: Car) {
        guard let command = car.command(for: change) else { return }
        carCheck?.cancel()
        carCheck = Task {
            // On its own, so that the next change doesn't cancel this one with the look that follows it.
            await Task { await perform(command) }.value
            try? await Task.sleep(for: responseTimeout)
            if !Task.isCancelled { await look(at: car) }
        }
    }

    func isPending(_ control: Car.Control, on car: Car) -> Bool { isPending(Car.key(of: control, on: car.id)) }

    /// Home Assistant only reads the car every ten minutes. This reads it now, without waking it.
    func look(at car: Car) async {
        if let entity = car.controls?[.lock] { await perform(.readCar(through: entity)) }
    }
}
