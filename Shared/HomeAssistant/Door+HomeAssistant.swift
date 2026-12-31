extension Door {
    func reading(_ entity: EntityState?) -> Door {
        let isStill = ["locked", "unlocked", "jammed"].contains(entity?.state)
        return Door(id: id, name: name, state: State(entity), since: isStill ? entity?.lastChanged : nil)
    }
}

extension Door.State {
    /// A door that is still locking isn't locked yet, so only a finished lock counts.
    init(_ entity: EntityState?) {
        self = switch entity?.state {
        case "locked": .locked
        case "unlocked", "locking", "unlocking", "open", "opening": .unlocked
        case "jammed": .jammed
        default: .unreachable
        }
    }
}
