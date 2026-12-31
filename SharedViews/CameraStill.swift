import SwiftUI

/// A camera's newest picture, or a camera symbol while there is none.
struct CameraStill: View {
    let picture: CameraPicture?

    var body: some View {
        if let image = picture.flatMap({ UIImage(data: $0.data) }) {
            Image(uiImage: image).resizable()
        } else {
            Color.card.overlay { Image(systemName: "video.fill").font(.title).foregroundStyle(.secondary) }
        }
    }
}

extension CameraPicture? {
    /// Its shape, or that of most cameras while there is none.
    var size: CGSize {
        flatMap { UIImage(data: $0.data)?.size } ?? CGSize(width: 16, height: 9)
    }
}
