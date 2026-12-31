import Foundation

extension Door {
    /// Says that the lock is moving until it answers, never that it is done.
    func status(isMoving: Bool) -> String {
        switch state {
        case .locked: isMoving ? "Locking…" : "Locked"
        case .unlocked: isMoving ? "Unlocking…" : "Unlocked"
        case .jammed: "Jammed"
        case .unreachable: "Offline"
        }
    }

    /// How long it has been locked or unlocked, when that is known.
    func sinceText(at now: Date) -> String? {
        since.map { $0.isJustNow(at: now) ? "Just now" : "Since \($0.moment(at: now))" }
    }

    func symbol(isMoving: Bool) -> String {
        switch state {
        case .locked where !isMoving: "lock.fill"
        case .locked, .unlocked: "lock.open.fill"
        case .jammed: "exclamationmark.lock.fill"
        case .unreachable: "lock.slash.fill"
        }
    }
}
