import Foundation

/// Where something was in a camera's picture at one moment, as parts of the picture from its top left.
struct Sighting: Equatable, Sendable {
    let time: Date
    let box: CGRect
}
