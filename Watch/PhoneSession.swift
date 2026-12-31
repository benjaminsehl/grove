import WatchConnectivity

/// Sends messages to the iPhone app, which wakes up to answer them, and takes in its news for the Watch face.
final class PhoneSession: NSObject, WCSessionDelegate, Sendable {
    override init() {
        super.init()
        WCSession.default.delegate = self
        // Right away, because the iPhone may have woken the app to hand over news.
        WCSession.default.activate()
    }

    /// Gives up after a while, so a lost answer doesn't leave a change waiting forever.
    func send(_ message: Data, patience: Duration = .seconds(12)) async throws -> Data {
        let (answers, answer) = AsyncThrowingStream<Data, any Error>.makeStream()
        let timeout = Task {
            try await Task.sleep(for: patience)
            answer.finish(throwing: HomeAssistantError.notConnected)
        }
        defer { timeout.cancel() }
        try await waitUntilActive()
        WCSession.default.sendMessageData(message) {
            answer.yield($0)
            answer.finish()
        } errorHandler: {
            answer.finish(throwing: $0)
        }
        for try await data in answers { return data }
        throw HomeAssistantError.notConnected
    }

    /// Returns once everything the iPhone sent has arrived, so the system knows the app can rest again.
    func finishReceiving() async {
        try? await waitUntilActive()
        while WCSession.default.hasContentPending, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(100))
        }
    }

    private func waitUntilActive() async throws {
        guard WCSession.default.activationState != .activated else { return }
        WCSession.default.activate()
        for _ in 0..<150 {
            try await Task.sleep(for: .milliseconds(20))
            if WCSession.default.activationState == .activated { return }
        }
        throw HomeAssistantError.notConnected
    }

    func session(
        _ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: (any Error)?
    ) {}

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        guard let data = userInfo[WatchMessage.glanceKey] as? Data,
              let glance = try? WatchMessage.unpack(HouseGlance.self, from: data)
        else { return }
        WatchFace.show(glance)
    }
}
