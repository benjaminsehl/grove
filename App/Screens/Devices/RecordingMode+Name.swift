extension RecordingMode {
    var name: String {
        switch self {
        case .live: "Live only"
        case .picture: "Picture"
        case .sound: "Picture and sound"
        }
    }
}
