import AppIntents

struct ChooseScene: ControlConfigurationIntent {
    static let title: LocalizedStringResource = "Choose a Scene"

    @Parameter(title: "Scene") var scene: SceneEntity?
}
