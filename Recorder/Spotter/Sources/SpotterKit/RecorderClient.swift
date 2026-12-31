import AVFoundation

/// The recorder inside our go2rtc.
public struct RecorderClient: Sendable {
    public struct Piece: Decodable, Sendable {
        public let start: Int64
        public let end: Int64
    }

    struct Failure: Error, CustomStringConvertible {
        let status: Int
        var description: String { "the recorder answered \(status)" }
    }

    public struct Camera: Decodable, Equatable, Sendable {
        public let name: String
        /// Who sleeps there, when it watches naps.
        public let child: String?
    }

    private let server: URL
    private let session: URLSession

    public init(server: URL, token: String) {
        self.server = server
        let settings = URLSessionConfiguration.ephemeral
        settings.httpAdditionalHeaders = ["Authorization": "Bearer \(token)"]
        settings.timeoutIntervalForRequest = 60
        // Nothing is asked twice, and a cache would keep every answer.
        settings.urlCache = nil
        session = URLSession(configuration: settings)
    }

    public func cameras() async throws -> [Camera] {
        try await JSONDecoder().decode([Camera].self, from: data("cameras"))
    }

    /// What was recorded after a moment. Waits up to half a minute for something new.
    public func pieces(of camera: String, after time: Int64) async throws -> [Piece] {
        try await JSONDecoder().decode([Piece].self, from: data("\(camera)/pieces", ["after": time]))
    }

    public func video(of camera: String, piece: Piece) async throws -> AVURLAsset {
        try await AVURLAsset(mp4: data("\(camera)/clip.mp4", ["from": piece.start, "to": piece.end]))
    }

    public func keep(_ moment: Moment) async throws {
        try await send(moment, "PUT", to: "moments")
    }

    /// Says how far a camera was looked at, so that seeing nobody means something.
    public func report(_ camera: String, watchedUntil time: Int64) async throws {
        try await send(["until": time], "PUT", to: "\(camera)/watched")
    }

    /// Replaces all naps that were found to begin at or after a time.
    public func keep(_ naps: [Nap], from time: Int64, of camera: String) async throws {
        struct Found: Encodable {
            let from: Int64
            let naps: [Nap]
        }
        try await send(Found(from: time, naps: naps), "PUT", to: "\(camera)/naps")
    }

    /// Notifies the family's phones.
    public func push(title: String, text: String) async throws {
        try await send(["title": title, "text": text], "POST", to: "push")
    }

    private func send(_ content: some Encodable, _ method: String, to path: String) async throws {
        var request = URLRequest(url: server.appending(path: path))
        request.httpMethod = method
        request.httpBody = try JSONEncoder().encode(content)
        try check(await session.data(for: request).1)
    }

    private func address(_ path: String, _ query: [String: Int64]) -> URL {
        server.appending(path: path).appending(queryItems: query.map { URLQueryItem(name: $0, value: String($1)) })
    }

    private func data(_ path: String, _ query: [String: Int64] = [:]) async throws -> Data {
        let (data, answer) = try await session.data(from: address(path, query))
        try check(answer)
        return data
    }

    private func check(_ answer: URLResponse) throws {
        let status = (answer as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw Failure(status: status) }
    }
}
