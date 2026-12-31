/// Where the house is seen from on the first screen.
enum HouseAngle: String, Decodable, Sendable {
    /// From the front left and above, as into an open dollhouse.
    case dollhouse
    /// From straight above, as a plan.
    case above
}
