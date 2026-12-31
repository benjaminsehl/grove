/// One thing a fan can be asked to change. A speed or a preset also turns it on.
enum FanChange: Codable, Equatable, Sendable {
    case power(Bool)
    case speed(Double)
    case preset(String)
}
