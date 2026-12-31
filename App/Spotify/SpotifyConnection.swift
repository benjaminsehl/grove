import Foundation
import Observation

/// The sign-in to Spotify, and the questions asked with it.
@MainActor
@Observable
final class SpotifyConnection {
    private(set) var tokens: SpotifyTokens?
    /// When each address may be asked again, after Spotify said to stop.
    private var rests: [String: Date] = [:]
    private let keychain = SpotifyKeychain()
    /// Spotify can replace the token when it is renewed, so two renewals at once would break the sign-in.
    private var renewal: Task<SpotifyTokens, any Error>?

    init() {
        tokens = keychain.load()
    }

    func finish(_ signIn: SpotifySignIn, with callback: URL) async throws {
        guard let code = signIn.code(from: callback) else { throw SpotifyProblem.signedOut }
        keep(try await requestTokens([
            "grant_type": "authorization_code", "code": code,
            "redirect_uri": SpotifyApp.callback, "code_verifier": signIn.verifier,
        ], keeping: nil))
    }

    func signOut() {
        renewal?.cancel()
        keep(nil)
    }

    /// - Parameter path: What comes after the version in the address, such as `me/playlists`.
    func fetch<Reply: Decodable>(_ path: String, _ query: [String: String] = [:]) async throws -> Reply {
        try await fetch(address(of: path, query))
    }

    func fetch<Reply: Decodable>(_ url: URL) async throws -> Reply {
        try JSONDecoder().decode(Reply.self, from: await answer(to: URLRequest(url: url)))
    }

    /// Changes something, such as what plays. The answer is empty.
    func put(_ path: String, _ query: [String: String], _ body: (any Encodable)? = nil) async throws {
        var request = URLRequest(url: try address(of: path, query))
        request.httpMethod = "PUT"
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(body)
        }
        _ = try await answer(to: request)
    }

    func post(_ path: String, _ query: [String: String]) async throws {
        var request = URLRequest(url: try address(of: path, query))
        request.httpMethod = "POST"
        _ = try await answer(to: request)
    }

    private func address(of path: String, _ query: [String: String]) throws -> URL {
        var address = URLComponents(string: "https://api.spotify.com/v1/\(path)")
        if !query.isEmpty { address?.queryItems = query.map(URLQueryItem.init) }
        guard let url = address?.url else { throw SpotifyProblem.failed }
        return url
    }

    /// Asks Spotify's Web API, and asks again when that helps.
    private func answer(to question: URLRequest) async throws -> Data {
        guard let url = question.url else { throw SpotifyProblem.failed }
        if let end = rests[url.path()], end > .now { throw SpotifyProblem.resting(until: end) }
        var attempt = 0
        var rejected: String?
        while true {
            let access = try await freshTokens(insteadOf: rejected).access
            var request = question
            request.setValue("Bearer \(access)", forHTTPHeaderField: "Authorization")
            let (data, response) = try await URLSession.shared.data(for: request)
            switch step(after: response, data, attempt: attempt) {
            case .read: return data
            case .renewSignIn:
                // A new token that is turned down too means the sign-in is over.
                guard rejected == nil else {
                    keep(nil)
                    throw SpotifyProblem.signedOut
                }
                rejected = access
            case .retry(let wait):
                attempt += 1
                try await Task.sleep(for: .seconds(wait))
            case .stop(let problem):
                if case .resting(let end) = problem { rests[url.path()] = end }
                throw problem
            }
        }
    }

    private func step(after response: URLResponse, _ body: Data, attempt: Int) -> SpotifyNextStep {
        let response = response as? HTTPURLResponse
        return SpotifyNextStep(
            status: response?.statusCode ?? 0, body: body,
            retryAfter: response?.value(forHTTPHeaderField: "Retry-After").flatMap(TimeInterval.init),
            attempt: attempt, now: .now
        )
    }

    /// - Parameter rejected: An access token that Spotify turned down, however fresh it looks.
    private func freshTokens(insteadOf rejected: String? = nil) async throws -> SpotifyTokens {
        guard let tokens else { throw SpotifyProblem.signedOut }
        if tokens.isFresh(at: .now), tokens.access != rejected { return tokens }
        if let renewal { return try await renewal.value }
        let renewal = Task {
            try await requestTokens(["grant_type": "refresh_token", "refresh_token": tokens.refresh], keeping: tokens)
        }
        self.renewal = renewal
        defer { self.renewal = nil }
        do {
            let renewed = try await renewal.value
            keep(renewed)
            return renewed
        } catch SpotifyProblem.signedOut {
            keep(nil)
            throw SpotifyProblem.signedOut
        }
    }

    /// A sign-in runs out after six months, and Spotify then calls it an invalid grant. Any other failure may pass.
    private func requestTokens(_ form: [String: String], keeping old: SpotifyTokens?) async throws -> SpotifyTokens {
        guard let url = URL(string: "https://accounts.spotify.com/api/token") else { throw SpotifyProblem.failed }
        var body = URLComponents()
        body.queryItems = form.merging(["client_id": SpotifyApp.clientID]) { $1 }.map(URLQueryItem.init)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = body.percentEncodedQuery.map { Data($0.utf8) }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            let failure = try? JSONDecoder().decode([String: String].self, from: data)
            throw switch failure?["error"] {
            case "invalid_grant": SpotifyProblem.signedOut
            case "invalid_client": SpotifyProblem.wrongClientID
            default: SpotifyProblem.failed
            }
        }
        guard let tokens = try JSONDecoder().decode(SpotifyTokens.Reply.self, from: data).tokens(at: .now, keeping: old) else {
            throw SpotifyProblem.failed
        }
        return tokens
    }

    private func keep(_ tokens: SpotifyTokens?) {
        self.tokens = tokens
        keychain.save(tokens)
    }
}
