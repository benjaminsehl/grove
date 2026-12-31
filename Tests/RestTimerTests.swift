import Testing
@testable import Home

@MainActor
struct RestTimerTests {
    @Test func `it rests when nobody touches it`() async throws {
        let timer = RestTimer(delay: .milliseconds(20))
        timer.setReady(true)
        #expect(!timer.isResting)
        try await eventually { timer.isResting }
    }

    @Test func `it never rests when it isn't ready`() async throws {
        let timer = RestTimer(delay: .milliseconds(20))
        timer.setReady(true)
        timer.setReady(false)
        timer.touched()
        try await Task.sleep(for: .milliseconds(100))
        #expect(!timer.isResting)
    }

    @Test func `it doesn't rest while a camera is open`() async throws {
        let timer = RestTimer(delay: .milliseconds(20))
        timer.setReady(true)
        timer.hold(true)
        timer.touched()
        try await Task.sleep(for: .milliseconds(100))
        #expect(!timer.isResting)
        timer.hold(false)
        try await eventually { timer.isResting }
    }

    @Test func `a touch starts the wait again`() async throws {
        let timer = RestTimer(delay: .seconds(1))
        timer.setReady(true)
        try await Task.sleep(for: .milliseconds(600))
        timer.touched()
        try await Task.sleep(for: .milliseconds(600))
        #expect(!timer.isResting)
        try await eventually { timer.isResting }
    }

    @Test func `while resting, a touch changes nothing but waking does`() async throws {
        let timer = RestTimer(delay: .milliseconds(20))
        timer.setReady(true)
        try await eventually { timer.isResting }
        timer.touched()
        #expect(timer.isResting)
        timer.wake()
        #expect(!timer.isResting)
        try await eventually { timer.isResting }
    }

    @Test func `unplugging it goes back to the app`() async throws {
        let timer = RestTimer(delay: .milliseconds(20))
        timer.setReady(true)
        try await eventually { timer.isResting }
        timer.setReady(false)
        #expect(!timer.isResting)
    }
}
