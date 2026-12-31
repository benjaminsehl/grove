/// Runs the steps of a save one by one, so a step that fails can't stop the ones after it.
nonisolated struct SaveSteps {
    private(set) var problems: [String] = []

    /// Returns what the step made, or nil if it failed.
    mutating func run<Result>(_ name: String, _ step: () async throws -> sending Result) async -> sending Result? {
        do {
            return try await step()
        } catch {
            // The full description names the exact value that failed.
            problems.append("\(name): \(String(describing: error))")
            return nil
        }
    }
}
