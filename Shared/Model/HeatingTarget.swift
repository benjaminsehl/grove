/// The temperatures to keep between. Without either one, the heater is off.
struct HeatingTarget: Codable, Hashable, Sendable {
    /// Heat when it gets colder than this.
    var warmTo: Double?
    /// Cool when it gets hotter than this. Nil for heaters that can't cool.
    var coolTo: Double?

    static let off = HeatingTarget()

    /// What a heater is set to when it does this.
    var setting: ClimateSetting {
        ClimateSetting(mode: warmTo == nil ? .off : coolTo == nil ? .heat : .auto, warmTo: warmTo, coolTo: coolTo)
    }
}
