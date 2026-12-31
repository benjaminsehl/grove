import Foundation

/// Why Spotify didn't give what was asked, in words for the person.
enum SpotifyProblem: LocalizedError, Equatable {
    case signedOut, turnedDown, wrongClientID, failed, mayNotPlay
    /// Spotify only lists a receiver that this account has used.
    case unknownReceiver(name: String)
    /// Spotify limits how much an app may ask. Asking again before this time doesn't help.
    case resting(until: Date)

    var errorDescription: String? {
        switch self {
        case .signedOut: "Sign in to Spotify again."
        case .turnedDown: """
            Spotify turned this account down. The app’s owner needs Spotify Premium, and everyone else has to be added \
            under User Management in Spotify’s developer dashboard. If that’s all in order, sign out and in again.
            """
        case .wrongClientID: "Spotify doesn’t recognize Grove. Check its Client ID in Spotify’s developer dashboard."
        case .mayNotPlay: "Sign in to Spotify once more, and Grove can play in the theatre."
        case .unknownReceiver(let name): """
            Spotify doesn’t see \(name) yet. In the Spotify app, at home, choose \(name) as the speaker once and play \
            something. Then try again here.
            """
        case .failed: "Spotify didn’t answer. Try again in a moment."
        case .resting(let end): "Spotify is taking a break from Grove. Try again after \(end.formatted(Self.time(of: end)))."
        }
    }

    /// The day matters only when it isn't today.
    private static func time(of end: Date) -> Date.FormatStyle {
        let time = Date.FormatStyle(date: .omitted, time: .shortened)
        return Calendar.current.isDateInToday(end) ? time : time.weekday(.wide)
    }
}
