import Foundation
import Testing
@testable import Home

struct NapTests {
    private let utc = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()
    /// 1 PM on 12 January 1970.
    private let now = Date(timeIntervalSince1970: 11 * 86_400 + 13 * 3600)

    private func nap(_ hoursAgo: Double, _ hours: Double?) -> Nap {
        let asleep = now - hoursAgo * 3600
        return Nap(asleep: asleep, woke: hours.map { asleep + $0 * 3600 }, slept: (hours ?? 0) * 3600)
    }

    @Test func `the recorder's sleeps become naps, and one goes on`() throws {
        let json = Data(#"[{"asleep":1000,"woke":61000,"slept":50000,"ending":"alone"},{"asleep":90000,"slept":0}]"#.utf8)
        let naps = try JSONDecoder().decode([RecorderAnswer.Sleep].self, from: json).map(\.nap)
        #expect(naps[0] == Nap(asleep: Date(timeIntervalSince1970: 1), woke: Date(timeIntervalSince1970: 61), slept: 50))
        #expect(naps[1].woke == nil)
        #expect(naps[1].length(at: Date(timeIntervalSince1970: 150)) == 60)
    }

    @Test func `a day has its naps but not the night`() {
        // From 10 PM, 5 AM, 9 AM and noon on.
        let week = NapDay.week(of: NapLog(naps: [nap(15, 6), nap(8, 2), nap(4, 1.5), nap(1, nil)]), until: now, in: utc)
        #expect(week.count == 7)
        #expect(week[0].naps.count == 2)
        #expect(week[0].total(at: now) == 2.5 * 3600)
        #expect(week[1].naps.isEmpty)
        #expect(week[0].time.start == now - 7 * 3600)
        #expect(week[0].place(of: nap(4, 1.5).time(at: now)) == 3.0 / 14 ... 4.5 / 14)
        #expect(week[0].place(of: nap(1, nil).time(at: now)).upperBound == 0.5)
    }

    @Test func `a correction says which nap it is about`() {
        let old = nap(4, 1), start = Int(old.asleep.timeIntervalSince1970) * 1000
        let moved = NapCorrection(old, to: DateInterval(start: old.asleep + 600, duration: 1200), at: now)
        #expect((moved.asleep, moved.woke) == (start + 600_000, start + 1_800_000))
        #expect((moved.from, moved.to, moved.gone) == (start, start + 3_600_000, false))
        let gone = NapCorrection(nap(1, nil), to: nil, at: now)
        #expect(gone.gone)
        #expect(gone.to - gone.from == 3_600_000)
        #expect(gone.woke > gone.asleep)
        let new = NapCorrection(nil, to: DateInterval(start: old.asleep, duration: 60), at: now)
        #expect((new.from, new.to, new.gone) == (start, start + 60_000, false))
    }

    @Test func `missing video is not known, but the future and short breaks are no hole`() throws {
        let json = Data(#"{"stretches":[[1000,2000],[3000,61000]],"movement":[]}"#.utf8)
        #expect(try JSONDecoder().decode(RecorderAnswer.Timeline.self, from: json).recorded.map(\.duration) == [1, 58])
        func stretch(_ from: Double, _ to: Double) -> DateInterval { DateInterval(start: now + from * 60, end: now + to * 60) }
        let day = stretch(-420, 420)
        let log = NapLog(recorded: [stretch(-500, -130), stretch(-125, -120), stretch(-75, -1)])
        #expect(log.missing(during: day, at: now) == [stretch(-120, -75)])
        #expect(NapLog().missing(during: day, at: now) == [stretch(-420, 0)])
        #expect(NapLog().missing(during: stretch(60, 90), at: now).isEmpty)
    }

    @Test @MainActor func `the demo's naps can be set right and removed`() async throws {
        let history = HouseStore(service: DemoHouseService()).history
        let naps = try await history.naps(on: "backyard.camera").naps
        #expect(naps == naps.sorted { $0.asleep < $1.asleep })
        let first = try #require(naps.first), time = DateInterval(start: first.asleep, duration: 600)
        try await history.correct(first, on: "backyard.camera", to: time)
        #expect(try await history.naps(on: "backyard.camera").naps.first?.slept == 600)
        let changed = try #require(try await history.naps(on: "backyard.camera").naps.first)
        try await history.correct(changed, on: "backyard.camera", to: nil)
        #expect(try await history.naps(on: "backyard.camera").naps.count == naps.count - 1)
    }
}
