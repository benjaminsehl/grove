import Foundation

/// One signed-in connection to Home Assistant's WebSocket API.
/// https://developers.home-assistant.io/docs/api/websocket
actor HomeAssistantSocket {
    typealias Command = [String: JSONValue]

    private struct Header: Decodable {
        struct Failure: Decodable {
            let message: String
        }

        let type: String
        let id: Int?
        let success: Bool?
        let error: Failure?
    }

    private struct Reply<Result: Decodable>: Decodable {
        let result: Result
    }

    private struct Event<Content: Decodable>: Decodable {
        let event: Content
    }

    /// The address it connected to.
    let url: URL
    private let task: URLSessionWebSocketTask
    private var lastID = 0
    private var replies: [Int: CheckedContinuation<Data, any Error>] = [:]
    private var subscriptions: [Int: AsyncThrowingStream<Data, any Error>.Continuation] = [:]
    private var isClosed = false

    /// Opens the connection and signs in.
    init(url: URL, token: String) async throws {
        self.url = url
        task = URLSession.shared.webSocketTask(with: url)
        // A large home's entity list is well over the default limit of 1 MB.
        task.maximumMessageSize = 64 << 20
        task.resume()
        do {
            try await signIn(token: token)
        } catch {
            task.cancel(with: .goingAway, reason: nil)
            throw error
        }
        Task { await receiveMessages() }
    }

    nonisolated func close() {
        task.cancel(with: .goingAway, reason: nil)
    }

    func fetch<Result: Decodable>(_ command: Command) async throws -> Result {
        let data = try await reply(to: command, id: nextID())
        return try JSONDecoder().decode(Reply<Result>.self, from: data).result
    }

    func run(_ command: Command) async throws {
        _ = try await reply(to: command, id: nextID())
    }

    func subscribe<Content: Decodable & Sendable>(
        _ command: Command, to content: Content.Type
    ) async throws -> some AsyncSequence<Content, any Error> & Sendable {
        let id = nextID()
        // Listen before asking: the first event can arrive right behind the reply.
        let (events, continuation) = AsyncThrowingStream<Data, any Error>.makeStream()
        subscriptions[id] = continuation
        continuation.onTermination = { reason in
            if case .cancelled = reason { Task { await self.unsubscribe(id) } }
        }
        _ = try await reply(to: command, id: id)
        return events.map { try JSONDecoder().decode(Event<Content>.self, from: $0).event }
    }

    /// Otherwise Home Assistant would go on sending, and keep a camera's direct video open.
    private func unsubscribe(_ id: Int) async {
        guard subscriptions.removeValue(forKey: id) != nil, !isClosed else { return }
        try? await run(["type": "unsubscribe_events", "subscription": .number(Double(id))])
    }

    /// Closes the connection when the server stops answering, as it does when the phone changes networks.
    /// Otherwise a dead connection can look fine for minutes.
    func keepAlive(every interval: Duration = .seconds(10), patience: Duration = .seconds(5)) async {
        while !isClosed, (try? await Task.sleep(for: interval)) != nil {
            let deadline = closing(after: patience)
            try? await run(["type": "ping"])
            deadline.cancel()
        }
    }

    private nonisolated func closing(after patience: Duration) -> Task<Void, any Error> {
        Task {
            try await Task.sleep(for: patience)
            close()
        }
    }

    private func signIn(token: String) async throws {
        let deadline = closing(after: .seconds(10))
        defer { deadline.cancel() }
        try await withTaskCancellationHandler {
            try await exchange(token: token)
        } onCancel: {
            close()
        }
    }

    private func exchange(token: String) async throws {
        guard try await receive().header.type == "auth_required" else {
            throw HomeAssistantError.unexpectedMessage
        }
        try await send(["type": "auth", "access_token": .string(token)])
        guard try await receive().header.type == "auth_ok" else {
            throw HomeAssistantError.tokenRefused
        }
    }

    private func nextID() -> Int {
        lastID += 1
        return lastID
    }

    private func reply(to command: Command, id: Int) async throws -> Data {
        guard !isClosed else { throw HomeAssistantError.notConnected }
        return try await withCheckedThrowingContinuation { continuation in
            replies[id] = continuation
            Task {
                do {
                    try await send(command.merging(["id": .number(Double(id))]) { $1 })
                } catch {
                    replies.removeValue(forKey: id)?.resume(throwing: error)
                }
            }
        }
    }

    private func send(_ message: Command) async throws {
        let data = try JSONEncoder().encode(message)
        try await task.send(.string(String(decoding: data, as: UTF8.self)))
    }

    private func receive() async throws -> (header: Header, data: Data) {
        let data = switch try await task.receive() {
        case .data(let data): data
        case .string(let text): Data(text.utf8)
        @unknown default: throw HomeAssistantError.unexpectedMessage
        }
        return (try JSONDecoder().decode(Header.self, from: data), data)
    }

    private func receiveMessages() async {
        do {
            while true {
                let (header, data) = try await receive()
                handle(header, data)
            }
        } catch {
            isClosed = true
            replies.values.forEach { $0.resume(throwing: error) }
            replies = [:]
            subscriptions.values.forEach { $0.finish(throwing: error) }
            subscriptions = [:]
        }
    }

    private func handle(_ header: Header, _ data: Data) {
        guard let id = header.id else { return }
        if header.type == "event" {
            subscriptions[id]?.yield(data)
        } else if header.success == false {
            let message = header.error?.message ?? "Home Assistant couldn’t do that."
            replies.removeValue(forKey: id)?.resume(throwing: HomeAssistantError.commandFailed(message))
        } else {
            replies.removeValue(forKey: id)?.resume(returning: data)
        }
    }
}
