extension HomeAssistantSocket {
    /// How long the home address has before the away address is tried as well.
    private static let headStart = Duration.seconds(1)

    /// Connects through whichever of the server's addresses answers first, starting with the one at home.
    static func open(_ server: Server) async throws -> HomeAssistantSocket {
        let result = await withTaskGroup(
            of: Result<HomeAssistantSocket, any Error>.self, returning: Result<HomeAssistantSocket, any Error>.self
        ) { group in
            for (index, url) in server.webSocketURLs.enumerated() {
                group.addTask {
                    do {
                        try await Task.sleep(for: headStart * index)
                        return .success(try await HomeAssistantSocket(url: url, token: server.token))
                    } catch {
                        return .failure(error)
                    }
                }
            }
            return await firstConnection(in: &group)
        }
        return try result.get()
    }

    private static func firstConnection(
        in group: inout TaskGroup<Result<HomeAssistantSocket, any Error>>
    ) async -> Result<HomeAssistantSocket, any Error> {
        var winner: HomeAssistantSocket?
        var problem: any Error = HomeAssistantError.notConnected
        for await result in group {
            switch result {
            case .success(let socket) where winner == nil:
                winner = socket
                group.cancelAll()
            case .success(let late):
                late.close()
            case .failure(let error):
                // A refused token says more than an address that doesn't answer.
                if problem as? HomeAssistantError != .tokenRefused { problem = error }
            }
        }
        return winner.map(Result.success) ?? .failure(problem)
    }
}
