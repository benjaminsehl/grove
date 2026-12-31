import AppIntents
import SwiftUI
import WidgetKit

/// A Control Center button that runs one scene.
struct SceneControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(kind: "scene", intent: ChooseScene.self) { configuration in
            ControlWidgetButton(action: RunScene(scene: configuration.scene?.id ?? "")) {
                Label(configuration.scene?.name ?? "Choose a Scene", systemImage: configuration.scene?.symbol ?? "sparkles")
            }
            .tint(.glow)
        }
        .displayName("Scene")
        .description("Runs a scene.")
        .promptsForUserConfiguration()
    }
}
