import SwiftUI

/// The everyday scenes fill the screen, and the rest are below them.
struct ScenesPage: View {
    @Environment(HouseStore.self) private var store

    var body: some View {
        TimelineView(.everyMinute) { context in
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(scenes) { SceneButton(scene: $0, now: context.date) }
                }
            }
        }
        .navigationTitle("Scenes")
    }

    private var scenes: [HouseScene] {
        guard let house = store.house else { return [] }
        let everyday = house.everydayScenes
        return everyday + house.scenes.filter { !everyday.contains($0) }
    }
}

#Preview {
    NavigationStack { ScenesPage() }.modifier(DemoPreview())
}
