import SwiftUI

/// A saved photo, small.
struct PhotoThumbnail: View {
    let file: URL
    @State private var picture: CGImage?

    var body: some View {
        Color.card
            .overlay {
                if let picture {
                    Image(decorative: picture, scale: 1).resizable().scaledToFill()
                }
            }
            .clipped()
            .task(id: file) { picture = await PhotoFile.thumbnail(of: file, longestSide: 500) }
    }
}
