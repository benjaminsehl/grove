import SwiftUI

/// The cover of a song or playlist. The iPhone gets it, because the Watch can't reach the house by itself.
struct Cover<Placeholder: View>: View {
    let url: URL?
    @ViewBuilder let placeholder: Placeholder
    @Environment(HouseStore.self) private var store
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                placeholder
            }
        }
        .animation(.smooth, value: image)
        .task(id: url) { await load() }
        .accessibilityHidden(true)
    }

    /// Keeps the old cover until the new one is here.
    private func load() async {
        var data: Data?
        if let url { data = try? await store.artwork(at: url) }
        if !Task.isCancelled { image = data.flatMap { UIImage(data: $0) } }
    }
}
