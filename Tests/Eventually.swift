import Testing

/// Waits up to two seconds for something that happens in its own time.
@MainActor
func eventually(_ condition: () async throws -> Bool) async throws {
    for _ in 0..<200 {
        if try await condition() { return }
        try await Task.sleep(for: .milliseconds(10))
    }
    Issue.record("It never happened")
}
