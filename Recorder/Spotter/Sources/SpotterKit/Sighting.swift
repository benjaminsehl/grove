import Foundation

/// Something found in one picture.
public struct Sighting: Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case person, animal
    }

    public let kind: Kind
    /// Parts of the picture, from its top left.
    public let box: CGRect
    /// Sure enough to begin a moment. Others only continue one.
    public let isSure: Bool

    public init(kind: Kind, box: CGRect, isSure: Bool = true) {
        self.kind = kind
        self.box = box
        self.isSure = isSure
    }
}
