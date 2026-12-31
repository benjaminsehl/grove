import Foundation

extension HouseScene {
    /// The state of a scene is the time it last ran. A script has that in an attribute.
    func reading(_ entity: EntityState?) -> HouseScene {
        var scene = self
        scene.lastRun = (entity?.attributes["last_triggered"]?.string ?? entity?.state).flatMap(Date.init(homeAssistantText:))
        scene.isRunning = id.hasPrefix("script.") ? entity?.state == "on" : nil
        return scene
    }
}
