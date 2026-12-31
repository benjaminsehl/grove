import Foundation

extension Appliance.Kind {
    var name: String {
        switch self {
        case .washer: "Washer"
        case .dryer: "Dryer"
        case .dishwasher: "Dishwasher"
        }
    }

    var symbol: String {
        switch self {
        case .washer: "washer.fill"
        case .dryer: "dryer.fill"
        case .dishwasher: "dishwasher.fill"
        }
    }
}

extension Appliance {
    var isBusy: Bool {
        if case .busy = state { true } else { false }
    }

    /// What it is doing, with the time left or the time it finished when it says so.
    func status(at now: Date) -> String {
        switch state {
        case .busy: timeLeft(at: now).map { "\(shortStatus), \($0) left" } ?? shortStatus
        case .finished:
            finish.flatMap { $0 <= now ? "Finished at \($0.formatted(date: .omitted, time: .shortened))" : nil } ?? shortStatus
        default: shortStatus
        }
    }

    /// What fits in half a row: the time left, or else what it is doing.
    func briefStatus(at now: Date) -> String {
        guard isBusy else { return shortStatus }
        return timeLeft(at: now, width: .abbreviated).map { "\($0) left" } ?? shortStatus
    }

    /// Without any times, for one line about the whole house.
    var shortStatus: String {
        switch state {
        case .off: "Off"
        case .ready: "Ready"
        case .scheduled: "Starts later"
        case .paused: "Paused"
        case .finished: "Finished"
        case .needsAttention: "Needs attention"
        case .busy(let step): step
        case .unknown: "No status yet"
        case .unreachable: "Offline"
        }
    }

    /// Whole minutes, rounded up so it never says zero.
    private func timeLeft(at now: Date, width: Duration.UnitsFormatStyle.UnitWidth = .wide) -> String? {
        guard let finish, finish > now else { return nil }
        let minutes = (finish.timeIntervalSince(now) / 60).rounded(.up)
        return Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: width))
    }
}
