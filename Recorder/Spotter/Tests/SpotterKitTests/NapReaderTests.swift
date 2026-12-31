import Testing
@testable import SpotterKit

struct NapReaderTests {
    /// A day in pieces of five seconds.
    private struct Room {
        private(set) var signs: [Signs] = []
        private(set) var now: Int64 = 1_800_000_000_000

        mutating func add(_ minutes: Double, _ change: (Int, inout Signs) -> Void = { _, _ in }) {
            for step in 0..<Int(minutes * 12) {
                var sign = Signs(start: now, end: now + 5000)
                change(step, &sign)
                signs.append(sign)
                now += 5000
            }
        }

        mutating func visit(_ minutes: Double) { add(minutes) { $1.moving = 4000; $1.share = 0.3; $1.person = 0.9 } }
        /// Turns over for ten seconds every eight minutes.
        mutating func sleep(_ minutes: Double) {
            add(minutes) {
                $1.person = 0.38
                if $0 % 96 == 50 || $0 % 96 == 51 { $1.moving = 5000; $1.share = 0.02 }
            }
        }
        mutating func play(_ minutes: Double) { add(minutes) { $1.moving = 4000; $1.share = 0.13; $1.person = 0.6 } }
        mutating func cry(_ minutes: Double) { add(minutes) { $1.voice = 4000; $1.person = 0.38 } }
        mutating func addLongPiece(minutes: Int64) {
            var sign = Signs(start: now, end: now + minutes * 60_000)
            (sign.person, sign.moving) = (0.38, 90_000)
            signs.append(sign)
            now = sign.end
        }
        mutating func lose(_ minutes: Double) { now += Int64(minutes * 60_000) }

        var naps: [Nap] { NapReader().naps(in: signs) }
    }

    private func minutes(_ time: Int64) -> Double { Double(time) / 60_000 }

    @Test func aNapFromBedToWaking() throws {
        var room = Room()
        room.visit(5)
        let down = room.now
        room.play(4)
        let asleep = room.now
        room.sleep(60)
        #expect(room.naps.first?.woke == nil)
        let woke = room.now
        room.play(3)
        let nap = try #require(room.naps.first)
        #expect(room.naps.count == 1)
        #expect(abs(minutes(nap.down - down)) < 0.2)
        #expect(abs(minutes(nap.asleep - asleep)) < 0.2)
        #expect(abs(minutes(try #require(nap.woke) - woke)) < 0.2)
        #expect(nap.ending == .alone)
    }

    @Test func wakingIsNoticedWithinTwoAndAHalfMinutes() {
        var room = Room()
        room.visit(2)
        room.sleep(40)
        room.play(0.5)
        #expect(room.naps.first?.woke == nil)
        room.play(1.8)
        #expect(room.naps.first?.woke != nil)
    }

    @Test func cryingWakesWithoutAnyMovement() {
        var room = Room()
        room.visit(2)
        room.sleep(40)
        room.cry(2)
        #expect(room.naps.first?.ending == .alone)
    }

    @Test func stirringIsNotWaking() {
        var room = Room()
        room.visit(2)
        for _ in 0..<3 {
            room.sleep(20)
            room.play(0.5)
        }
        room.sleep(5)
        #expect(room.naps.count == 1)
        #expect(room.naps.first?.woke == nil)
    }

    @Test func anEmptyRoomIsNoNap() {
        var room = Room()
        room.visit(5)
        room.add(180)
        #expect(room.naps.isEmpty)
    }

    /// An empty room, a short nap, then an empty room with a little going on in the hall.
    @Test func theFirstRealNap() throws {
        var room = Room()
        room.add(48) { if $0 == 130 { $1.moving = 500; $1.share = 0.0004 } }
        room.visit(1.5)
        let asleep = room.now
        room.sleep(29.5)
        let woke = room.now
        room.play(4)
        room.visit(0.5)
        room.add(2) { $1.moving = 2500; $1.share = 0.13; $1.voice = 1500 }
        room.add(90)
        let nap = try #require(room.naps.first)
        #expect(room.naps.count == 1)
        #expect(abs(minutes(nap.asleep - asleep)) < 0.2)
        #expect(abs(minutes(try #require(nap.woke) - woke)) < 0.2)
        #expect(nap.ending == .alone)
    }

    /// A piece lasts until the next full picture, which took minutes when most of a camera's video got lost.
    @Test func aVeryLongPieceIsAGap() throws {
        var room = Room()
        room.visit(2)
        room.sleep(20)
        room.addLongPiece(minutes: 3)
        #expect(room.naps.count == 1)
        room.sleep(20)
        room.addLongPiece(minutes: 3)
        let nap = try #require(room.naps.first)
        #expect(room.naps.count == 1)
        #expect(nap.woke == nil)
        #expect(abs(minutes(nap.slept) - 43) < 0.5)
    }

    /// Whatever the limits are.
    @Test func aPieceLongerThanTheWindowIsRead() {
        var limits = NapReader.Limits(), room = Room()
        (limits.window, limits.gap) = (30_000, 600_000)
        room.sleep(20)
        room.addLongPiece(minutes: 3)
        #expect(NapReader(limits: limits).naps(in: room.signs).count == 1)
    }

    @Test func outOfSightForAWhileIsStillANap() {
        var room = Room()
        room.visit(2)
        room.sleep(20)
        room.add(15)
        room.sleep(20)
        #expect(room.naps.count == 1)
        #expect(room.naps.first?.woke == nil)
        room.add(25)
        #expect(room.naps.first?.ending == .unknown)
    }

    @Test func aParentLookingInDoesNotEndTheNap() {
        var room = Room()
        room.visit(2)
        room.sleep(30)
        room.visit(1)
        room.sleep(30)
        #expect(room.naps.count == 1)
        #expect(room.naps.first?.woke == nil)
    }

    @Test func liftedOutAsleepEndsWithTheVisit() {
        var room = Room()
        room.visit(2)
        room.sleep(50)
        let fetched = room.now
        room.visit(2)
        room.add(120)
        #expect(room.naps.map(\.woke) == [fetched])
        #expect(room.naps.first?.ending == .visit)
    }

    @Test func aShortDropoutChangesNothing() {
        var room = Room()
        room.visit(2)
        for _ in 0..<20 {
            room.sleep(2)
            room.lose(0.3)
            room.play(0.1)
        }
        #expect(room.naps.count == 1)
        #expect(room.naps.first?.woke == nil)
    }

    @Test func aCameraThatIsAwayMeansNeitherAsleepNorAwake() {
        var room = Room()
        room.visit(2)
        room.sleep(30)
        let lost = room.now
        room.lose(90)
        room.add(5)
        #expect(room.naps.map(\.woke) == [lost])
        #expect(room.naps.first?.ending == .unknown)
    }

    @Test func wokeAndFellAsleepAgainIsOneNap() throws {
        var room = Room()
        room.visit(2)
        room.sleep(30)
        room.play(5)
        room.sleep(30)
        let nap = try #require(room.naps.first)
        #expect(room.naps.count == 1)
        #expect(abs(minutes(nap.slept) - 60) < 2)
    }

    /// By the numbers of the first night: up to 34 busy seconds a minute, without a sound.
    @Test func aRestlessMinuteOrTwoIsNotWaking() {
        var room = Room()
        room.visit(2)
        room.sleep(60)
        room.add(3) { $1.moving = 1900; $1.share = 0.1; $1.person = 0.52 }
        room.sleep(8)
        room.add(3) { $1.moving = 2200; $1.share = 0.11; $1.person = 0.53 }
        room.sleep(5)
        #expect(room.naps.count == 1)
        #expect(room.naps.first?.woke == nil)
    }

    @Test func missingVideoDoesNotSplitASleep() throws {
        var room = Room()
        room.visit(2)
        room.sleep(60)
        room.lose(24)
        room.sleep(30)
        room.add(23)
        room.sleep(30)
        let nap = try #require(room.naps.first)
        #expect(room.naps.count == 1)
        #expect(nap.woke == nil)
        #expect(abs(minutes(nap.slept) - 167) < 0.5)
    }

    @Test func missingVideoWithAVisitOrAnAwakeChildSplitsIt() {
        for isVisit in [true, false] {
            var room = Room()
            room.visit(2)
            room.sleep(60)
            room.lose(15)
            if isVisit { room.visit(5) } else { room.play(5) }
            room.lose(isVisit ? 15 : 0)
            room.sleep(30)
            #expect(room.naps.count == 2)
        }
    }

    /// As on the second afternoon: something as tall as the picture that never moved.
    @Test func aTallThingIsNeitherAVisitorNorAChild() throws {
        func thing(_ sign: inout Signs) { (sign.person, sign.personX, sign.personY) = (1, 0.91, 0.5) }
        var empty = Room()
        empty.visit(1)
        empty.add(60) { thing(&$1) }
        #expect(empty.naps.isEmpty)

        var room = Room()
        room.visit(1)
        room.add(40) { thing(&$1); $1.child = 0.38 }
        #expect(room.naps.first?.woke == nil)
        room.add(4) { thing(&$1); $1.child = 0.6; $1.moving = 4000; $1.share = 0.1 }
        #expect(room.naps.count == 1)
        #expect(room.naps.first?.ending == .alone)
    }

    /// As on the second afternoon: not found by the detector all nap long, then heard.
    @Test func neverSeenButHeardWakingUp() throws {
        var room = Room()
        room.visit(1)
        let asleep = room.now
        room.add(62) { if $0 == 500 { $1.moving = 5000 } }
        #expect(room.naps.isEmpty)
        let woke = room.now
        room.add(3) { $1.moving = 4500; $1.voice = $0 % 3 == 0 ? 3000 : 0; $1.share = 0.1 }
        let nap = try #require(room.naps.first)
        #expect(room.naps.count == 1)
        #expect(nap.asleep == asleep)
        #expect(abs(minutes(try #require(nap.woke) - woke)) < 0.2)
        #expect(nap.ending == .alone)
        room.visit(1)
        room.add(60)
        #expect(room.naps == [nap])
    }

    @Test func neverSeenButHeardBeforeAndAfter() {
        var room = Room()
        room.visit(1)
        room.add(2) { $1.moving = 4500; $1.voice = 3000; $1.share = 0.1 }
        room.add(60)
        room.add(3) { $1.moving = 4500; $1.voice = 3000; $1.share = 0.1 }
        #expect(room.naps.count == 1)
        #expect(room.naps.first.map { abs(minutes($0.slept) - 60) < 0.5 } == true)
        #expect(room.naps.first?.ending == .alone)
    }

    /// Lifted out, heard from the hall for a while, and ten minutes later someone looks in.
    @Test func heardOnTheWayOutIsNoNap() {
        var room = Room()
        room.visit(2)
        room.add(1.5) { $1.moving = 4000; $1.voice = 3000; $1.share = 0.08 }
        room.add(12)
        #expect(room.naps.isEmpty)
        room.visit(0.2)
        room.add(5)
        #expect(room.naps.isEmpty)
    }

    /// Someone small who plays there, or children in the hall, are no proof of a nap before that.
    @Test func otherChildrenAreNoNap() {
        for change: (Int, inout Signs) -> Void in [
            { $1.moving = 4000; $1.share = 0.1; $1.person = 0.6 }, { $1.voice = 4000 },
        ] {
            var room = Room()
            room.visit(1)
            room.add(60)
            room.add(5, change)
            room.add(30)
            #expect(room.naps.isEmpty)
        }
    }

    @Test func twoNapsInADay() {
        var room = Room()
        for _ in 0..<2 {
            room.visit(3)
            room.sleep(70)
            room.play(4)
            room.visit(3)
            room.add(150)
        }
        #expect(room.naps.count == 2)
        #expect(room.naps.allSatisfy { $0.ending == .alone })
    }
}
