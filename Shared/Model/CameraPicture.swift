import Foundation

/// One picture from a camera, and when the app got it.
struct CameraPicture: Equatable, Sendable {
    let data: Data
    let time: Date
}
