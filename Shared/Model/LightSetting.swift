/// How to turn a light on: how bright, and in which white. Nil for what the light can't do.
struct LightSetting: Codable, Equatable, Sendable {
    var level: Double?
    var color: LightColor?
}
