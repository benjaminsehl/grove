import SwiftUI

/// Keeps a print of every picture that a change of floors needs, so the first one doesn't wait for any. A print takes
/// little memory, so only the floor in view also has the pictures for lamps that change.
@MainActor
@Observable
final class FloorStage {
    private(set) var prints: [FloorPrint] = []
    private(set) var kit: FloorStageKit?
    /// The folders of the pictures that SwiftUI can show right now.
    private(set) var loaded: Set<URL> = []
    @ObservationIgnored private var printer: FloorPrinter?

    func note(_ scene: FloorScene, isLoaded: Bool) {
        guard isLoaded != loaded.contains(scene.folder) else { return }
        if isLoaded { loaded.insert(scene.folder) } else { loaded.remove(scene.folder) }
    }

    /// Until then, and without the pictures for it, floors fade into each other.
    func isReady(for floors: [FloorScenes]) -> Bool {
        floors.count > 1 && kit != nil && floors.dropLast().allSatisfy { $0.open?.scene.rise != nil }
            && floors.flatMap(\.matches).allSatisfy { match in prints.contains { $0.look.scene.folder == match.scene.folder } }
    }

    func update(to looks: [FloorLook]) async {
        // A light that is being dimmed changes many times in a row.
        if !prints.isEmpty { try? await Task.sleep(for: .milliseconds(150)) }
        guard !Task.isCancelled, let kit = try? await FloorStageKit.shared.value else { return }
        let printer = printer ?? FloorPrinter(kit: kit)
        self.printer = printer
        self.kit = kit
        prints.removeAll { print in !looks.contains { $0.scene.folder == print.look.scene.folder } }
        for look in looks where !prints.contains(where: { $0.look == look }) {
            let print = await printer.print(look) { [scene = look.scene, light = look.light] pictures in
                await FloorPhotos.images(pictures, of: scene, in: light)
            }
            guard !Task.isCancelled else { return }
            guard let print else { continue }
            prints.removeAll { $0.look.scene.folder == look.scene.folder }
            prints.append(print)
        }
    }
}

extension EnvironmentValues {
    /// Whether the stage draws the floors right now, because they move or their own pictures aren't there yet.
    @Entry var isFloorOnStage = false
    /// Nil where floors don't change.
    @Entry var floorStage: FloorStage?
}
