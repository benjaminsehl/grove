import Foundation

/// Something a camera saw for a while, as the recorder keeps it. Times are milliseconds since 1970.
public struct Moment: Codable, Equatable, Sendable {
    public let id: String
    public let camera: String
    public let kind: Sighting.Kind
    public let start: Int64
    public var end: Int64
    /// Where it was: time, then left, top, width and height as parts of the picture.
    public var path: [[Double]]
}
