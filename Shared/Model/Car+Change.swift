extension Car {
    /// What a change to one of its controls is kept under, so that several can be on their way at once.
    static func key(of control: Control, on id: Car.ID) -> String { "\(id)/\(control.rawValue)" }

    func has(_ control: Control) -> Bool { controls?[control] != nil }

    /// A full car, or one that gets no power, has nothing to start.
    var canSwitchCharging: Bool { has(.charging) && (charging == .charging || charging == .waiting) }

    /// Nil when the car doesn't offer it.
    func command(for change: CarChange) -> HouseCommand? {
        controls?[change.control].map { .setCar(id, change, through: $0) }
    }

    /// A copy with the changes that are meant for it.
    func setting(_ states: [String: DeviceState]) -> Car {
        Control.allCases.reduce(self) { car, control in
            guard case .car(let change) = states[Self.key(of: control, on: id)] else { return car }
            return car.applying(change)
        }
    }

    func applying(_ change: CarChange) -> Car {
        var car = self
        switch change {
        case .locked(let isLocked): car.isLocked = isLocked
        case .climate(let isOn): car.isClimateOn = isOn
        case .temperature(let degrees): car.target = degrees
        case .defrost(let isOn): car.isDefrosting = isOn
        case .charging(let isOn): car.charging = isOn ? .charging : .waiting
        case .limit(let limit): car.limit = limit
        case .trunk(let isOpen): car.set(.trunk, isOpen: isOpen)
        case .openFrunk: car.set(.frunk, isOpen: true)
        case .windows(let isOpen): car.set(.window, isOpen: isOpen)
        case .sentry(let isOn): car.isOnGuard = isOn
        case .flash, .honk: break
        }
        return car
    }

    func satisfies(_ change: CarChange) -> Bool {
        func agree(_ own: Double?, _ wanted: Double, within margin: Double) -> Bool {
            own.map { abs($0 - wanted) < margin } ?? false
        }
        return switch change {
        case .temperature(let degrees): agree(target, degrees, within: 0.3)
        case .limit(let limit): agree(self.limit, limit, within: 0.006)
        // A full battery stops by itself.
        case .charging(false): charging != .charging
        default: applying(change) == self
        }
    }

    private mutating func set(_ part: Part, isOpen: Bool) {
        openParts = Part.allCases.filter { $0 == part ? isOpen : openParts.contains($0) }
    }
}
