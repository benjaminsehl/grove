/// Finds the naps in what a room showed. It always reads the whole day again, so a restart loses nothing and later signs
/// can correct earlier ones.
///
/// The room is either visited, when something large moves or a grown person is seen, or the child is alone in it, or it is empty.
/// The detector that finds people also finds the child in bed, asleep or not. In an empty room it finds nobody.
public struct NapReader: Sendable {
    /// A starting point. How tall a child in bed and a grown person look depends on where the camera hangs.
    public struct Limits: Sendable {
        /// A part of the picture this large is a grown person moving.
        public var visitor = 0.2
        /// A grown person who stays this close to one spot is a thing that only looks like one, as a curtain can.
        public var stillness = 0.03
        /// A visitor who holds still for this long has left.
        public var visitEnd: Int64 = 45_000
        /// Nothing known for longer than this is a gap: neither asleep nor awake.
        public var gap: Int64 = 60_000
        /// The child is awake when the child was busy for `busy` of the last `window`.
        public var window: Int64 = 180_000
        public var busy = 0.5
        /// Quiet for longer than this, and the busy time before it doesn't belong to the waking.
        public var rest: Int64 = 30_000
        /// Calm for this long means asleep, from when it began.
        public var calm: Int64 = 10 * minute
        /// How long the child has to be seen before the child counts as there, and how long the child can then be out of sight, as under a
        /// blanket.
        public var proof: Int64 = 30_000
        public var longestUnseen: Int64 = 20 * minute
        /// By day the detector can miss the child for a whole nap. But the child can't come in without a visit, so when the child is heard for
        /// this long the child was there since the last one, unless that was too long ago.
        public var heard: Int64 = 15_000
        public var longestHidden: Int64 = 150 * minute
        /// Awake for less than this between two sleeps, it was one nap.
        public var pause: Int64 = 20 * minute
        /// When video was missing or the child was out of sight for less than this, and the child was calm on both sides of it, the child slept on.
        public var longestBreak: Int64 = 60 * minute

        public init() {}
    }

    public static let minute: Int64 = 60_000

    private struct Stretch {
        var start, end: Int64
        var signs: ArraySlice<Signs>
        var isAfterVisit = false
        /// What came after it. Nil when it goes on until now.
        var ending: Nap.Ending?
    }

    private struct Sleep {
        var down, start, end: Int64
        /// How it ended, or nil when it goes on as far as known.
        var ending: Nap.Ending?
    }

    private let limits: Limits

    public init(limits: Limits = Limits()) {
        self.limits = limits
    }

    /// Signs come in order of time. A piece longer than a gap had no full picture for that long, because most of it got lost
    /// on the way from the camera. So it is a gap too.
    public func naps(in signs: [Signs]) -> [Nap] {
        let signs = signs.filter { $0.end > $0.start && $0.end - $0.start <= limits.gap }
        let visits = visits(in: signs)
        return join(stretches(in: signs, visits: visits).flatMap(whenHeIsThere).flatMap(sleeps),
                    visits: visits.indices.filter { visits[$0] }.map { signs[$0].start })
    }

    /// Whether each piece shows a visitor.
    private func visits(in signs: [Signs]) -> [Bool] {
        var last: (x: Double, y: Double)?
        return signs.map { sign in
            guard sign.person >= Signs.grownPerson else { return sign.share >= limits.visitor }
            guard let x = sign.personX, let y = sign.personY else { return true }
            defer { last = (x, y) }
            guard let last else { return true }
            return sign.share >= limits.visitor || max(abs(x - last.x), abs(y - last.y)) > limits.stillness
        }
    }

    private func isSeen(_ sign: Signs) -> Bool {
        (sign.child ?? (sign.person < Signs.grownPerson ? sign.person : 0)) > 0
    }

    /// The times without a visitor and without a gap.
    private func stretches(in signs: [Signs], visits: [Bool]) -> [Stretch] {
        var found: [Stretch] = []
        var first = signs.startIndex
        var lastVisit: Int64?
        var isAfterVisit = false
        func close(at index: Int, _ ending: Nap.Ending?) {
            guard first < index else { return }
            found.append(Stretch(
                start: signs[first].start, end: signs[index - 1].end, signs: signs[first..<index],
                isAfterVisit: isAfterVisit, ending: ending
            ))
        }
        for index in signs.indices {
            let sign = signs[index]
            if index > signs.startIndex, sign.start - signs[index - 1].end > limits.gap {
                if lastVisit == nil { close(at: index, .unknown) }
                (first, lastVisit, isAfterVisit) = (index, nil, false)
            }
            if visits[index] {
                if lastVisit == nil { close(at: index, .visit) }
                lastVisit = sign.end
            } else if let visit = lastVisit, sign.end - visit >= limits.visitEnd {
                // The child was left alone when the visitor was last seen.
                first = signs[...index].lastIndex { $0.end <= visit }.map { $0 + 1 } ?? index
                (lastVisit, isAfterVisit) = (nil, true)
            }
        }
        if lastVisit == nil { close(at: signs.endIndex, nil) }
        return found
    }

    /// A child's voice alone can come from the hall.
    private func isHeard(_ sign: Signs) -> Bool {
        sign.voice >= 1500 && sign.moving >= 1500
    }

    /// The parts of a stretch in which the child is seen again and again, or heard at the end.
    private func whenHeIsThere(in stretch: Stretch) -> [Stretch] {
        let seen = stretch.signs.indices.filter { isSeen(stretch.signs[$0]) || isHeard(stretch.signs[$0]) }
        guard var first = seen.first else { return [] }
        // The child was there from the start when the child is seen soon after it.
        if stretch.signs[first].start - stretch.start <= limits.window
            || stretch.isAfterVisit && wasHidden(in: stretch, since: stretch.start, until: first) {
            first = stretch.signs.startIndex
        }
        var found: [Stretch] = []
        var last = seen[0]
        var total: Int64 = 0
        func close(at end: Int, _ ending: Nap.Ending?) {
            guard total >= limits.proof else { return }
            let signs = stretch.signs[first...end]
            found.append(Stretch(start: signs[first].start, end: signs[end].end, signs: signs, ending: ending))
        }
        for index in seen {
            let end = stretch.signs[last].end
            if stretch.signs[index].start - end > limits.longestUnseen, !wasHidden(in: stretch, since: end, until: index) {
                close(at: last, .unknown)
                (first, total) = (index, 0)
            }
            last = index
            total += stretch.signs[index].end - stretch.signs[index].start
        }
        // When the child was only heard, that may have been someone else on the way out, so nothing after it counts.
        if stretch.end - stretch.signs[last].end > limits.longestUnseen || !stretch.signs[first...last].contains(where: isSeen) {
            close(at: last, .unknown)
        } else {
            close(at: stretch.signs.endIndex - 1, stretch.ending)
        }
        return found
    }

    private func wasHidden(in stretch: Stretch, since start: Int64, until index: Int) -> Bool {
        let time = stretch.signs[index].start
        guard time - start <= limits.longestHidden else { return false }
        let soon = stretch.signs[index...].prefix { $0.start - time <= limits.window }
        return soon.filter(isHeard).reduce(0) { $0 + $1.voice } >= limits.heard
    }

    private func activity(of sign: Signs) -> Int64 {
        min(sign.end - sign.start, max(sign.moving, sign.voice))
    }

    /// The calm times of a stretch that are long enough.
    private func sleeps(in stretch: Stretch) -> [Sleep] {
        var found: [Sleep] = []
        var calmStart = stretch.start
        func close(at end: Int64, _ ending: Nap.Ending?) {
            guard end - calmStart >= limits.calm else { return }
            found.append(Sleep(down: stretch.start, start: calmStart, end: end, ending: ending))
        }
        // The window's signs, and how long the child was busy in them.
        var first = stretch.signs.startIndex
        var busy: Int64 = 0
        var isAwake = false
        for index in stretch.signs.indices {
            let sign = stretch.signs[index]
            busy += activity(of: sign)
            while first < index, sign.end - stretch.signs[first].start > limits.window {
                busy -= activity(of: stretch.signs[first])
                first += 1
            }
            let isBusy = Double(busy) >= Double(limits.window) * limits.busy
            if isBusy, !isAwake {
                // The child woke when it began. Turning over well before that isn't part of it.
                var woke = sign.start
                for earlier in stretch.signs[first...index].reversed() where activity(of: earlier) > 0 {
                    guard woke - earlier.end <= limits.rest else { break }
                    woke = earlier.start
                }
                close(at: woke, .alone)
            } else if !isBusy, isAwake {
                calmStart = stretch.signs[first...index].last { activity(of: $0) > 0 }?.end ?? sign.start
            }
            isAwake = isBusy
        }
        if !isAwake { close(at: stretch.end, stretch.ending) }
        return found
    }

    /// Joins the sleeps with only a short time between them. A visit doesn't end a nap when the child sleeps on.
    private func join(_ sleeps: [Sleep], visits: [Int64]) -> [Nap] {
        var naps: [(nap: Nap, end: Int64)] = []
        /// Nothing says that the child woke before this sleep.
        func sleptOn(until sleep: Sleep, from end: Int64) -> Bool {
            naps.last?.nap.ending == .unknown && sleep.start == sleep.down && sleep.start - end < limits.longestBreak
                && !visits.contains { (end..<sleep.start).contains($0) }
        }
        for sleep in sleeps {
            let length = sleep.end - sleep.start, woke = sleep.ending == nil ? nil : sleep.end
            if let last = naps.last, sleptOn(until: sleep, from: last.end) || sleep.start - last.end < limits.pause {
                if sleptOn(until: sleep, from: last.end) { naps[naps.count - 1].nap.slept += sleep.start - last.end }
                (naps[naps.count - 1].nap.woke, naps[naps.count - 1].nap.ending) = (woke, sleep.ending)
                naps[naps.count - 1].nap.slept += length
                naps[naps.count - 1].end = sleep.end
            } else {
                naps.append((Nap(down: sleep.down, asleep: sleep.start, woke: woke, ending: sleep.ending, slept: length), sleep.end))
            }
        }
        return naps.map(\.nap)
    }
}
