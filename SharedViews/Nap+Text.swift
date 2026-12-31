import Foundation

extension Nap {
    /// "1:04 – 2:16 PM", or when it began while the child still sleeps.
    var hours: String {
        guard let woke else { return "Asleep since \(asleep.formatted(date: .omitted, time: .shortened))" }
        return (asleep..<max(asleep, woke)).formatted(date: .omitted, time: .shortened)
    }
}

extension TimeInterval {
    /// "1h 12m"
    var napLength: String {
        Duration.seconds((self / 60).rounded(.down) * 60).formatted(.units(allowed: [.hours, .minutes], width: .narrow))
    }
}
