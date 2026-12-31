extension DirectVideoAnswer {
    /// An event of Home Assistant's `camera/webrtc/offer`.
    struct Event: Decodable {
        struct Candidate: Decodable {
            let candidate: String
        }

        let type: String
        let answer: String?
        let candidate: Candidate?
        let message: String?
    }

    /// Nothing for events that don't matter here.
    init?(_ event: Event) throws {
        if event.type == "error" { throw HomeAssistantError.commandFailed(event.message ?? "The camera has no direct video.") }
        if let description = event.answer {
            self = .description(description)
        } else if let route = event.candidate?.candidate, !route.isEmpty {
            self = .route(route)
        } else {
            return nil
        }
    }
}
