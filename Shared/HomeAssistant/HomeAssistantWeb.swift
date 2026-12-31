import Foundation

/// The few things Home Assistant only takes over plain web requests, such as writing an automation or a camera's picture.
struct HomeAssistantWeb: Sendable {
    private struct Problem: Decodable {
        let message: String?
        /// What is wrong with each answer in a setup.
        let errors: [String: JSONValue]?

        var text: String? { message ?? errors?.values.compactMap { $0.string ?? $0.strings?.first }.first }
    }

    /// Keeps nothing on the device, because camera pictures are private.
    private static let forgetful = URLSession(configuration: .ephemeral)

    let address: URL
    let token: String

    /// - Parameter patience: How many seconds to wait for an answer.
    func get(_ path: String, _ query: [URLQueryItem], patience: TimeInterval = 15) async throws -> Data {
        var request = URLRequest(url: address.appending(path: path).appending(queryItems: query), timeoutInterval: patience)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await Self.forgetful.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw HomeAssistantError.commandFailed("Home Assistant couldn’t get that.")
        }
        return data
    }

    /// - Parameter patience: How many seconds to wait for an answer.
    @discardableResult
    func post(_ path: String, _ body: [String: JSONValue], patience: TimeInterval = 60) async throws -> Data {
        var request = URLRequest(url: address.appending(path: path), timeoutInterval: patience)
        request.httpMethod = "POST"
        request.httpBody = try JSONEncoder().encode(body)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return try await change(request)
    }

    func delete(_ path: String) async throws {
        var request = URLRequest(url: address.appending(path: path))
        request.httpMethod = "DELETE"
        _ = try await change(request)
    }

    private func change(_ request: URLRequest) async throws -> Data {
        var request = request
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200, 201: return data
        case 401: throw HomeAssistantError.commandFailed("Only a Home Assistant administrator can change that.")
        default:
            let problem = try? JSONDecoder().decode(Problem.self, from: data)
            throw HomeAssistantError.commandFailed(problem?.text ?? "Home Assistant couldn’t save that.")
        }
    }
}
