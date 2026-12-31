import Foundation

/// What to do with an answer from Spotify's Web API.
/// https://developer.spotify.com/documentation/web-api/concepts/api-calls
enum SpotifyNextStep: Equatable {
    case read, renewSignIn, stop(SpotifyProblem)
    case retry(after: TimeInterval)

    /// How often one question is asked again, and the longest a person is kept waiting for it.
    private static let retries = 3
    private static let patience: TimeInterval = 10
    /// How long to stay away when Spotify doesn't say.
    private static let rest: TimeInterval = 3600

    /// - Parameter attempt: How many times this was asked before.
    init(status: Int, body: Data, retryAfter: TimeInterval?, attempt: Int, now: Date) {
        switch status {
        case 200..<300: self = .read
        case 401: self = .renewSignIn
        case 403: self = .stop(.turnedDown)
        case 429:
            if Self.isOverQuota(body) {
                self = .stop(.resting(until: now + (retryAfter ?? Self.rest)))
            } else if let wait = retryAfter, wait > Self.patience {
                self = .stop(.resting(until: now + wait))
            } else {
                self = attempt < Self.retries ? .retry(after: retryAfter ?? 1) : .stop(.failed)
            }
        case 500...: self = attempt < Self.retries ? .retry(after: pow(2, Double(attempt))) : .stop(.failed)
        default: self = .stop(.failed)
        }
    }

    private static func isOverQuota(_ body: Data) -> Bool {
        struct Reply: Decodable {
            let error: [String: Reason]
        }
        /// The error also holds a number and a message, which don't matter here.
        struct Reason: Decodable {
            let text: String?
            init(from decoder: any Decoder) throws { text = try? decoder.singleValueContainer().decode(String.self) }
        }
        return (try? JSONDecoder().decode(Reply.self, from: body))?.error["reason"]?.text == "QUOTA_EXCEEDED"
    }
}
