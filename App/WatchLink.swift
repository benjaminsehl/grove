import UIKit
import WatchConnectivity

/// Lets the Watch use this iPhone's connection to the house, even while the app is in the background.
@MainActor
final class WatchLink: NSObject {
    /// How long to stay connected after the Watch last asked for something.
    private static let rest = Duration.seconds(10)

    private var relay: HouseRelay
    private var closing: Task<Void, Never>?
    private var backgroundTask = UIBackgroundTaskIdentifier.invalid

    init(service: any HouseService) {
        relay = HouseRelay(service: service)
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func use(_ service: any HouseService) {
        let old = relay
        relay = HouseRelay(service: service)
        Task { await old.close() }
    }

    /// Sends news for the Watch face, if Home is on it. The system passes on about 50 a day at once, and the rest later.
    func show(_ glance: HouseGlance) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated,
              WCSession.default.isComplicationEnabled, let news = try? WatchMessage.pack(glance)
        else { return }
        WCSession.default.transferCurrentComplicationUserInfo([WatchMessage.glanceKey: news])
    }

    private func answer(_ message: Data) async -> Data {
        closing?.cancel()
        stayAwake()
        defer { closeAfterRest() }
        do {
            let request = try WatchMessage.unpack(WatchRequest.self, from: message)
            return try WatchMessage.pack(await relay.answer(request))
        } catch {
            return Data()
        }
    }

    private func closeAfterRest() {
        closing?.cancel()
        closing = Task {
            try? await Task.sleep(for: Self.rest)
            if !Task.isCancelled { await close() }
        }
    }

    /// Without this, iOS could pause the app in the middle of an answer.
    private func stayAwake() {
        guard backgroundTask == .invalid else { return }
        backgroundTask = UIApplication.shared.beginBackgroundTask { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                Task { await self.close() }
            }
        }
    }

    private func close() async {
        let finished = backgroundTask
        backgroundTask = .invalid
        await relay.close()
        if finished != .invalid { UIApplication.shared.endBackgroundTask(finished) }
    }
}

extension WatchLink: WCSessionDelegate {
    nonisolated func session(
        _ session: WCSession, didReceiveMessageData message: Data, replyHandler: @escaping (Data) -> Void
    ) {
        // Called once, from any thread, which WatchConnectivity allows but doesn't declare.
        nonisolated(unsafe) let reply = replyHandler
        Task { reply(await answer(message)) }
    }

    nonisolated func session(
        _ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: (any Error)?
    ) {}

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    /// The person switched to another Watch.
    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
}
