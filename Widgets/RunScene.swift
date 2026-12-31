import AppIntents

struct RunScene: AppIntent {
    static let title: LocalizedStringResource = "Run a Scene"
    static let isDiscoverable = false

    @Parameter(title: "Scene") var scene: String

    init() {}

    init(scene: HouseScene.ID) {
        self.scene = scene
    }

    func perform() async throws -> some IntentResult {
        let scene = scene
        try await WidgetHouse().perform { house in
            house.scene(scene).map { .run($0.id) }
        }
        return .result()
    }
}
