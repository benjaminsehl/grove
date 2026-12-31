import Foundation

/// What this iPhone remembers about telling the house where it is, also after iOS restarts the app in the background.
struct PhoneRecord: Codable, Equatable {
    private static let key = "phoneRecord"
    /// How long the house waits at least before it hears the same again, in seconds.
    static let quiet: TimeInterval = 60 * 60

    let personID: String
    let personName: String
    /// The phone in Home Assistant.
    let entityID: String
    /// Where Home Assistant takes this phone's messages.
    let webhook: String
    let zone: HomeZone
    /// What said where the person is before, to put back when this is turned off.
    let earlierTrackers: [String]
    /// Whether the house goes by this phone yet. It has to hear from it first, so nobody is ever nowhere.
    var isInUse = false
    /// The last thing the house heard.
    var told: Whereabouts?
    /// When the house heard it, or heard it again.
    var toldAt: Date?
    /// What it still has to hear.
    var untold: Whereabouts?

    /// Whether the phone is home, as far as it knows.
    var isHome: Bool? { (untold ?? told)?.isHome }

    /// Whether what the house still has to hear is only what it knows already.
    var isRepeat: Bool { untold != nil && untold == told }

    /// Takes in where the phone is, and says whether to tell the house now. What it knows already is worth repeating now
    /// and then: it tells a phone that is away from one that fell silent. What it missed is told only once the phone
    /// looked again, so the house never hears that someone came home who has left since.
    /// - Parameter isSure: Whether the phone looked, and didn't just go by what it knew.
    mutating func note(_ now: Whereabouts, isSure: Bool, at time: Date = .now) -> Bool {
        if now.isNews(after: untold ?? told) {
            untold = now
            return true
        }
        guard isSure else { return false }
        if untold == nil, time.timeIntervalSince(toldAt ?? .distantPast) >= Self.quiet {
            untold = told
        }
        return untold != nil
    }

    mutating func heard(_ news: Whereabouts, at time: Date = .now) {
        told = news
        toldAt = time
        // The phone may have moved on while it was telling.
        if untold == news { untold = nil }
    }

    static func load() -> PhoneRecord? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(PhoneRecord.self, from: $0) }
    }

    func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }

    static func delete() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}
