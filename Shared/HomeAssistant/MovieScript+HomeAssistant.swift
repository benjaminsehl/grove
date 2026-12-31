extension MovieScript {
    static let homeAssistantID = "script.watch_a_movie"

    init?(in states: [String: EntityState]) {
        guard let state = states[Self.homeAssistantID], state.isReachable else { return nil }
        self.init(id: Self.homeAssistantID, isRunning: state.state == "on")
    }
}
