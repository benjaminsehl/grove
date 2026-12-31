import OSLog
import Synchronization
@preconcurrency import WebRTC

/// One camera's video straight from the house, over WebRTC. It only receives.
@MainActor
final class DirectVideo {
    /// Sends the house an offer, and gives its answers.
    typealias Ask = @MainActor (String) async throws -> AsyncThrowingStream<DirectVideoAnswer, any Error>

    /// Only one camera is heard at a time, so they share this.
    static let sound = CameraSound()
    private static let factory: RTCPeerConnectionFactory = {
        RTCInitializeSSL()
        return RTCPeerConnectionFactory(
            encoderFactory: RTCDefaultVideoEncoderFactory(), decoderFactory: RTCDefaultVideoDecoderFactory(), audioDevice: sound
        )
    }()

    private static let log = Logger(subsystem: "Grove", category: "cameras")

    /// Counts the pictures that arrive, on WebRTC's own thread.
    private final class Pictures: NSObject, RTCVideoRenderer {
        private let total = Mutex(0)
        var count: Int { total.withLock { $0 } }

        func setSize(_ size: CGSize) {}
        func renderFrame(_ frame: RTCVideoFrame?) { total.withLock { $0 += 1 } }
    }

    /// Notices the first sound, on WebRTC's own thread.
    private final class Sounds: NSObject, RTCRtpReceiverDelegate {
        private let first = Mutex(false)
        var hasArrived: Bool { first.withLock { $0 } }

        func rtpReceiver(_ receiver: RTCRtpReceiver, didReceiveFirstPacketFor mediaType: RTCRtpMediaType) {
            first.withLock { $0 = true }
        }
    }

    /// Whether sound really arrives. The house can announce some and then send none.
    var hasSound: Bool { sounds.hasArrived }
    /// Whether its sound may be heard. More than one camera can play at once.
    var isAudible = false {
        didSet { audio?.track?.isEnabled = isAudible }
    }
    /// Whether to give up early when the house answers but no picture comes.
    private let isBriefTry: Bool
    let track: RTCVideoTrack
    private let connection: RTCPeerConnection
    private let pictures = Pictures()
    private let sounds = Sounds()
    /// Only reports to `sounds` for as long as something holds on to it.
    private let audio: RTCRtpReceiver?
    private var seen = 0
    private var hasFailed = false
    /// Whether its sound stopped while the pictures went on. Only a new connection brings it back.
    private var hasLostSound = false
    private let started = ContinuousClock.now
    /// When the house answered, which is when a connection should follow soon.
    private var answered: ContinuousClock.Instant?

    init?(isBriefTry: Bool) {
        self.isBriefTry = isBriefTry
        let configuration = RTCConfiguration()
        configuration.sdpSemantics = .unifiedPlan
        configuration.bundlePolicy = .maxBundle
        let receiving = RTCRtpTransceiverInit()
        receiving.direction = .recvOnly
        guard
            let connection = Self.factory.peerConnection(with: configuration, constraints: Self.noConstraints, delegate: nil),
            let track = connection.addTransceiver(of: .video, init: receiving)?.receiver.track as? RTCVideoTrack
        else { return nil }
        audio = connection.addTransceiver(of: .audio, init: receiving)?.receiver
        audio?.delegate = sounds
        audio?.track?.isEnabled = false
        self.connection = connection
        self.track = track
        track.add(pictures)
    }

    /// Sets the video up, then listens for more routes until cancelled.
    func connect(_ ask: Ask) async {
        do {
            let offer = try await offer()
            log("offer")
            var early: [String] = []
            for try await answer in try await ask(offer) {
                switch answer {
                case .description(let description):
                    try await accept(description)
                    early.forEach(add)
                case .route(let route):
                    if answered == nil { early.append(route) } else { add(route) }
                }
            }
        } catch {
            hasFailed = true
        }
    }

    func look() -> VideoPatience.Look {
        let count = pictures.count
        defer { seen = count }
        if seen == 0, count > 0 { log("first picture") }
        if isAudible, hasLostSound { return .failed }
        if count > seen { return .playing }
        if hasFailed || connection.connectionState == .failed { return .failed }
        return isUnreachable && count == 0 || isStuck ? .failed : .waiting
    }

    /// Whether it is time to ask again. A picture usually comes within a second of the answer, or after five more when the
    /// first one got lost.
    var isStuck: Bool {
        guard isBriefTry, pictures.count == 0, let answered else { return false }
        return answered.duration(to: .now) > .seconds(7)
    }

    /// Notices when the sound stops for good, until cancelled.
    func followSound() async {
        var packets = 0
        var shown = 0
        var silence = 0
        while !Task.isCancelled, !hasLostSound {
            try? await Task.sleep(for: .seconds(1))
            let newPackets = await soundPackets()
            let newShown = pictures.count
            // When the pictures stop as well, the camera itself may be away.
            silence = newPackets > 0 && newPackets == packets && newShown > shown ? silence + 1 : 0
            (packets, shown) = (newPackets, newShown)
            hasLostSound = silence >= 5
        }
        if hasLostSound { log("sound lost") }
    }

    /// How much sound has arrived. It comes all the time, also when the room is quiet.
    private func soundPackets() async -> Int {
        await withCheckedContinuation { continuation in
            connection.statistics { @Sendable report in
                let sound = report.statistics.values.first { $0.type == "inbound-rtp" && $0.values["kind"] as? String == "audio" }
                continuation.resume(returning: (sound?.values["packetsReceived"] as? NSNumber)?.intValue ?? 0)
            }
        }
    }

    /// Whether no route works from here, which is no different for the house's other videos. Nothing should wait long for that.
    var isUnreachable: Bool {
        guard let answered, connection.connectionState != .connected else { return false }
        return answered.duration(to: .now) > .seconds(5)
    }

    /// Shows where the time goes before there is video.
    private func log(_ step: String) {
        Self.log.info("Direct video, \(step, privacy: .public) after \(self.started.duration(to: .now), privacy: .public)")
    }

    func close() {
        track.remove(pictures)
        connection.close()
    }

    private static var noConstraints: RTCMediaConstraints {
        RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
    }

    /// What this device can play, with its addresses.
    private func offer() async throws -> String {
        let offer: String = try await withCheckedThrowingContinuation { continuation in
            connection.offer(for: Self.noConstraints) { @Sendable offer, error in
                if let offer {
                    continuation.resume(returning: offer.sdp)
                } else {
                    continuation.resume(throwing: error ?? HomeAssistantError.unexpectedMessage)
                }
            }
        }
        try await set { [connection] in
            connection.setLocalDescription(RTCSessionDescription(type: .offer, sdp: offer), completionHandler: $0)
        }
        // Its own addresses are known almost at once.
        for _ in 0 ..< 25 where connection.iceGatheringState != .complete { try await Task.sleep(for: .milliseconds(20)) }
        return connection.localDescription?.sdp ?? offer
    }

    private func accept(_ description: String) async throws {
        try await set { [connection] in
            connection.setRemoteDescription(RTCSessionDescription(type: .answer, sdp: description), completionHandler: $0)
        }
        answered = .now
        log("answer")
    }

    private func set(_ description: (@escaping @Sendable ((any Error)?) -> Void) -> Void) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            description { error in
                if let error { continuation.resume(throwing: error) } else { continuation.resume() }
            }
        }
    }

    /// A route that doesn't work only means that another one has to.
    private func add(_ route: String) {
        connection.add(RTCIceCandidate(sdp: route, sdpMLineIndex: 0, sdpMid: nil)) { @Sendable _ in }
    }
}
