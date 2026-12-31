import Foundation

/// A small, short film of what a camera recorded, to look through while a finger moves along the timeline.
/// A picture's place in the film is how long after the film's start it was taken.
struct PreviewFilm: Equatable, Sendable {
    let time: DateInterval
    let file: URL
}
