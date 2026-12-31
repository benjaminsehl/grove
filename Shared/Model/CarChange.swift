/// One thing the car can be asked to do.
enum CarChange: Codable, Equatable, Sendable {
    case locked(Bool)
    /// Heats or cools the cabin to the temperature it is set to.
    case climate(Bool)
    case temperature(Double)
    /// Full heat, for a frozen windshield.
    case defrost(Bool)
    case charging(Bool)
    /// How full it charges, from 0 to 1.
    case limit(Double)
    case trunk(isOpen: Bool)
    /// The car can't close its frunk.
    case openFrunk
    /// Open is only a little, to let air in.
    case windows(isOpen: Bool)
    /// Whether its cameras watch over it.
    case sentry(Bool)
    case flash
    case honk

    var control: Car.Control {
        switch self {
        case .locked: .lock
        case .climate: .climate
        case .temperature: .temperature
        case .defrost: .defrost
        case .charging: .charging
        case .limit: .limit
        case .trunk: .trunk
        case .openFrunk: .frunk
        case .windows: .windows
        case .sentry: .sentry
        case .flash: .lights
        case .honk: .horn
        }
    }

    /// Lights and the horn leave nothing behind to check.
    var hasResult: Bool { self != .flash && self != .honk }
}
