import SwiftUI

struct SceneGrid: View {
    let scenes: [HouseScene]

    var body: some View {
        // "Just now" turns into a time by itself.
        TimelineView(.everyMinute) { context in
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                ForEach(scenes) { SceneButton(scene: $0, now: context.date) }
            }
        }
    }
}
