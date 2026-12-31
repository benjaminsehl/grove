import Foundation

extension Date {
    /// Whether this was less than a minute before `now`. A server's clock can also be a little ahead.
    func isJustNow(at now: Date) -> Bool {
        now.timeIntervalSince(self) < 60
    }

    /// When something happened: "just now", "6:10 PM", "yesterday, 6:10 PM" or "Dec 20".
    func moment(at now: Date) -> String {
        if isJustNow(at: now) { return "just now" }
        let calendar = Calendar.current
        let time = formatted(date: .omitted, time: .shortened)
        if calendar.isDate(self, inSameDayAs: now) { return time }
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now)
        if yesterday.map({ calendar.isDate(self, inSameDayAs: $0) }) == true { return "yesterday, \(time)" }
        return formatted(.dateTime.month(.abbreviated).day())
    }
}
