/// The way into a room's picture, from another room or from outside it.
struct Passage {
    let room: String
    /// Which way someone walks, measured from the back of the house. Nil when a picture doesn't say.
    var heading: Float?
}
