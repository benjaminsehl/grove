/// The folder a photo goes in.
nonisolated enum PhotoKind: String, CaseIterable {
    /// Taken by the app as the camera moves.
    case frames
    /// A close-up the person asked for.
    case stills
}
