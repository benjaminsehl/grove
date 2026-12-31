import Foundation
import Testing
@testable import SpotterKit

struct NapWatchTests {
    private static let start: Int64 = 1_800_000_000_000

    /// The first test day begins at 8 AM in UTC.
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    private func sign(_ step: Int, moving: Int64 = 0, share: Double = 0) -> Signs {
        var sign = Signs(start: Self.start + Int64(step) * 5000, end: Self.start + Int64(step + 1) * 5000)
        (sign.moving, sign.share, sign.person) = (moving, share, share > 0.2 ? 0.9 : 0.38)
        return sign
    }

    /// Put to bed for two minutes, asleep for an hour, then awake.
    private func hour() -> [Signs] {
        (0..<24).map { sign($0, moving: 4000, share: 0.3) }
            + (24..<744).map { sign($0, moving: $0 % 96 == 0 ? 5000 : 0, share: 0.02) }
            + (744..<800).map { sign($0, moving: 5000, share: 0.02) }
    }

    @Test func onePushWhenHeWakes() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        var watch = try NapWatch(book: SignBook(camera: "Den", in: folder), calendar: calendar, now: Self.start)
        var woke: [Nap] = [], changes = 0
        for sign in hour() {
            guard let news = try watch.add(sign, now: sign.end + 8000) else { continue }
            changes += 1
            // The first news after a start is what is known so far: nothing.
            #expect(news.naps.count == (changes == 1 ? 0 : 1))
            if let nap = news.woke { woke.append(nap) }
            #expect(try watch.add(sign, now: sign.end + 9000) == nil)
        }
        #expect(woke.count == 1)
        #expect(changes < 75)
        // After a restart it goes on where it was, and tells nothing twice.
        let end = watch.end
        watch = try NapWatch(book: SignBook(camera: "Den", in: folder), calendar: calendar, now: Self.start + 800 * 5000)
        #expect(watch.end == end)
        let news = try #require(try watch.add(sign(800, moving: 5000, share: 0.02), now: Self.start + 801 * 5000))
        #expect(news.woke == nil)
        #expect(news.naps.count == 1)
        #expect(try watch.add(sign(801, moving: 5000, share: 0.02), now: Self.start + 802 * 5000) == nil)
    }

    /// What is read back begins in the middle of the first of two naps. The rest of that one is no nap of its own.
    @Test func aRestartInsideANapAddsNone() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let book = try SignBook(camera: "Den", in: folder), hours: Int64 = 3_600_000
        for sign in hour() {
            for later in [0, 30 * hours] {
                var sign = sign
                (sign.start, sign.end) = (sign.start + later, sign.end + later)
                try book.add(sign)
            }
        }
        let end = Self.start + 30 * hours + 800 * 5000
        // 36 hours before this, the child had slept for half an hour.
        let now = Self.start + 36 * hours + 384 * 5000
        var watch = try NapWatch(book: book, calendar: calendar, now: now)
        #expect(watch.end == end)
        var sign = Signs(start: now - 5000, end: now)
        sign.moving = 5000
        let news = try #require(try watch.add(sign, now: now))
        #expect(news.from > Self.start + hours)
        #expect(news.naps.map(\.asleep) == [Self.start + 30 * hours + 24 * 5000])
    }

    @Test func noPushAtNight() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        var night = calendar
        night.timeZone = try #require(TimeZone(secondsFromGMT: 14 * 3600))
        var watch = try NapWatch(book: SignBook(camera: "Den", in: folder), calendar: night, now: Self.start)
        for sign in hour() { #expect(try watch.add(sign, now: sign.end)?.woke == nil) }
    }

    @Test func oldNewsIsNoPush() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        var watch = try NapWatch(book: SignBook(camera: "Den", in: folder), calendar: calendar, now: Self.start)
        for sign in hour() { #expect(try watch.add(sign, now: Self.start + 24 * 3_600_000)?.woke == nil) }
    }
}
