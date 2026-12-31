import Foundation

/// Asks the recorder things over the web. It lets in whoever Home Assistant lets in.
struct RecorderWeb: Sendable {
    /// Keeps nothing on the device by itself, because the video is private.
    private static let session = URLSession(configuration: .ephemeral)

    let address: URL
    let token: String

    var headers: [String: String] { ["Authorization": "Bearer \(token)"] }

    func url(_ path: String, during time: DateInterval) -> URL {
        address.appending(path: path).appending(queryItems: [
            URLQueryItem(name: "from", value: time.start.milliseconds), URLQueryItem(name: "to", value: time.end.milliseconds),
        ])
    }

    func url(_ path: String, at date: Date) -> URL {
        address.appending(path: path).appending(queryItems: [URLQueryItem(name: "at", value: date.milliseconds)])
    }

    func get<Answer: Decodable>(_ url: URL) async throws -> Answer {
        let (data, response) = try await Self.session.data(for: request(url))
        guard response.isFine else { throw HomeAssistantError.commandFailed("The recorder couldn’t get that.") }
        return try JSONDecoder().decode(Answer.self, from: data)
    }

    func put(_ value: some Encodable, to url: URL) async throws {
        var request = request(url)
        request.httpMethod = "PUT"
        request.httpBody = try JSONEncoder().encode(value)
        let (_, response) = try await Self.session.data(for: request)
        guard response.isFine else { throw HomeAssistantError.commandFailed("The recorder couldn’t change that.") }
    }

    /// Saves an answer as a file, and returns when its video starts if the recorder says so. Nil when there is nothing.
    func download(_ url: URL, to file: URL) async throws -> (start: Date?, file: URL)? {
        let (part, response) = try await Self.session.download(for: request(url))
        defer { try? FileManager.default.removeItem(at: part) }
        if (response as? HTTPURLResponse)?.statusCode == 404 { return nil }
        guard response.isFine else { throw HomeAssistantError.commandFailed("The recorder couldn’t get that.") }
        try? FileManager.default.removeItem(at: file)
        try FileManager.default.moveItem(at: part, to: file)
        let start = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "X-Start").flatMap(Double.init)
        return (start.map { Date(timeIntervalSince1970: $0 / 1000) }, file)
    }

    private func request(_ url: URL) -> URLRequest {
        var request = URLRequest(url: url, timeoutInterval: 20)
        for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
        return request
    }
}

private extension URLResponse {
    var isFine: Bool { (self as? HTTPURLResponse)?.statusCode == 200 }
}

private extension Date {
    var milliseconds: String { String(Int(timeIntervalSince1970 * 1000)) }
}
