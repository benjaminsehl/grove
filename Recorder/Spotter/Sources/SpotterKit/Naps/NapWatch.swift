import Foundation

/// Follows one child's naps: keeps the signs, tells the recorder what changed, and says when to send a push.
public struct NapWatch: Sendable {
    /// What is looked at again each time. The naps that began in the first part may be cut off, so they stay as they are.
    private static let memory: Int64 = 36 * 3_600_000, lead: Int64 = 12 * 3_600_000
    /// A nap that goes on is only written again this often.
    private static let writeEvery: Int64 = 60_000
    /// News this old is none.
    private static let newsAge: Int64 = 10 * 60_000
    /// The hours in which waking up is worth a push. At night nobody wants one.
    private static let hours = 5..<20

    public struct News: Equatable, Sendable {
        public let naps: [Nap]
        public let from: Int64
        /// The nap the child just woke from.
        public let woke: Nap?
    }

    private let book: SignBook
    private let reader: NapReader
    private let calendar: Calendar
    private var signs: [Signs]
    /// Whether there were signs before the first of these, so that it can lie in the middle of a nap.
    private var isCut: Bool
    /// What the recorder was told. Nil after a start, because the rules may have changed since.
    private var known: [Nap]?
    private var written: Int64 = 0
    /// When the child fell asleep for the last nap that a push was about, so one nap gives only one.
    private var told: Int64 = 0

    /// Where to go on after a restart.
    public var end: Int64? { signs.last?.end }

    public init(book: SignBook, reader: NapReader = NapReader(), calendar: Calendar = .current, now: Int64) throws {
        (self.book, self.reader, self.calendar) = (book, reader, calendar)
        let start = now - Self.memory, noted = try book.signs(since: start - 24 * 3_600_000)
        signs = noted.filter { $0.end > start }
        isCut = signs.count < noted.count
        told = reader.naps(in: signs).last { $0.woke != nil }?.asleep ?? 0
    }

    /// Nil when there is nothing new.
    public mutating func add(_ sign: Signs, now: Int64) throws -> News? {
        if let end, sign.start < end { return nil }
        try book.add(sign)
        signs.append(sign)
        if let first = signs.first, sign.end - first.end > Self.memory + 3_600_000 {
            signs.removeAll { $0.end <= sign.end - Self.memory }
            isCut = true
        }
        let naps = reader.naps(in: signs)
        let isSame = naps.map(\.outline) == known?.map(\.outline)
        guard !isSame || naps.last?.woke == nil && !naps.isEmpty && sign.end - written >= Self.writeEvery else { return nil }
        (known, written) = (naps, sign.end)
        var woke: Nap?
        if let nap = naps.last, nap.ending == .alone, let time = nap.woke, nap.asleep > told, now - time < Self.newsAge, isDay(time) {
            (woke, told) = (nap, nap.asleep)
        }
        let from = (signs.first?.start ?? 0) + (isCut ? Self.lead : 0)
        return News(naps: naps.filter { $0.asleep >= from }, from: from, woke: woke)
    }

    private func isDay(_ time: Int64) -> Bool {
        Self.hours.contains(calendar.component(.hour, from: Date(timeIntervalSince1970: Double(time) / 1000)))
    }
}

private extension Nap {
    /// Without how long the child has slept, which changes all the time.
    var outline: [Int64?] { [down, asleep, woke] }
}
