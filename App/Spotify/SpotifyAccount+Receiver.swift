extension SpotifyAccount: ReceiverMusic {
    /// How often to look for a receiver that is still waking up, two seconds apart.
    private static let looks = 6

    func play(_ music: Music, from start: MusicStart?, isShuffled: Bool, on receiver: MediaPlayer) async throws {
        guard isSignedIn else { throw SpotifyProblem.signedOut }
        guard mayPlay else { throw SpotifyProblem.mayNotPlay }
        let device = try await device(for: receiver)
        try await connection.put("me/player/play", ["device_id": device], SpotifyPlayback(music, from: start))
        try await connection.put("me/player/shuffle", ["state": "\(isShuffled)", "device_id": device])
        // Spotify starts at the first song whatever the order, so shuffled music skips it.
        if isShuffled, start == nil { try await connection.post("me/player/next", ["device_id": device]) }
    }

    private func device(for receiver: MediaPlayer) async throws -> String {
        for look in 1...Self.looks {
            let reply: SpotifyReply.Devices = try await connection.fetch("me/player/devices")
            if let id = reply.receiver(named: receiver.name) { return id }
            if look < Self.looks { try await Task.sleep(for: .seconds(2)) }
        }
        throw SpotifyProblem.unknownReceiver(name: receiver.name)
    }
}
