extension RemoteButton {
    /// What each remote calls it in Home Assistant.
    func homeAssistantName(on system: MediaPlayer.System) -> String {
        switch system {
        case .appleTV: appleTVName
        case .xbox: xboxName
        case .samsung: samsungName
        case .android: androidName
        }
    }

    /// Back is its old name, Menu.
    private var appleTVName: String {
        switch self {
        case .up: "up"
        case .down: "down"
        case .left: "left"
        case .right: "right"
        case .select: "select"
        case .back: "menu"
        case .home: "home"
        case .skipBack: "skip_backward"
        case .skipForward: "skip_forward"
        }
    }

    private var xboxName: String {
        switch self {
        case .up: "Up"
        case .down: "Down"
        case .left, .skipBack: "Left"
        case .right, .skipForward: "Right"
        case .select: "A"
        case .back: "B"
        case .home: "Nexus"
        }
    }

    private var samsungName: String {
        switch self {
        case .up: "KEY_UP"
        case .down: "KEY_DOWN"
        case .left: "KEY_LEFT"
        case .right: "KEY_RIGHT"
        case .select: "KEY_ENTER"
        case .back: "KEY_RETURN"
        case .home: "KEY_HOME"
        case .skipBack: "KEY_REWIND"
        case .skipForward: "KEY_FF"
        }
    }

    private var androidName: String {
        switch self {
        case .up: "DPAD_UP"
        case .down: "DPAD_DOWN"
        case .left: "DPAD_LEFT"
        case .right: "DPAD_RIGHT"
        case .select: "DPAD_CENTER"
        case .back: "BACK"
        case .home: "HOME"
        case .skipBack: "MEDIA_REWIND"
        case .skipForward: "MEDIA_FAST_FORWARD"
        }
    }
}
