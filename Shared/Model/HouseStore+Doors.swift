extension HouseStore {
    func lock(_ door: Door) {
        send(.lock(door.id))
    }

    func unlock(_ door: Door) {
        send(.unlock(door.id))
    }
}
