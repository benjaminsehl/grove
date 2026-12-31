extension Projector.Change {
    init?(_ status: EntityState?) {
        switch status?.state {
        case "warming": self = .warming
        case "cooling": self = .cooling
        default: return nil
        }
    }
}

extension Projector.State {
    init(_ entity: EntityState?) {
        self = switch entity?.state {
        case "on": .on
        case "off": .off
        default: .unreachable
        }
    }
}
