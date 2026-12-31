import Foundation

extension Nap {
    /// A made-up week, always with the same times.
    static func demo(at now: Date) -> [Nap] {
        let calendar = Calendar.current, minute = 60.0
        let naps = (0..<7).flatMap { ago -> [Nap] in
            guard let day = calendar.date(byAdding: .day, value: -ago, to: calendar.startOfDay(for: now)) else { return [] }
            return [(start: 565.0, length: 65.0), (790, 85)].map { nap in
                let asleep = day + (nap.start + Double(ago * 7 % 25)) * minute
                let length = (nap.length - Double(ago * 11 % 30)) * minute
                return Nap(asleep: asleep, woke: asleep + length, slept: length)
            }
        }
        return naps.filter { $0.asleep < now }.sorted { $0.asleep < $1.asleep }
            .map { $0.time(at: now).end > now ? Nap(asleep: $0.asleep, woke: nil, slept: 0) : $0 }
    }
}
