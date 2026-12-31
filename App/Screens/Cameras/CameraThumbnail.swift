import SwiftUI

/// A camera's name on what it sees, with a new picture every ten seconds, or on what it saw at the chosen moment.
struct CameraThumbnail: View {
    let camera: Camera
    var isSmall = false
    @Environment(HouseStore.self) private var store

    var body: some View {
        let picture = store.cameras.latest[camera.id], isPast = PastVideo.shared.position != nil
        let shape = RoundedRectangle(cornerRadius: isSmall ? 14 : 20)
        TimelineView(.periodic(from: .now, by: 10)) { context in
            let status = isPast ? nil : camera.status(of: picture, at: context.date)
            Color.card
                .overlay {
                    CameraStill(picture: picture)
                        .scaledToFill()
                        .opacity(picture != nil && status != nil ? 0.5 : 1)
                }
                .overlay { if isPast { PastPicture(camera: camera.id) } }
                .overlay(alignment: .bottomLeading) { label(status) }
        }
        .aspectRatio(16 / 9, contentMode: .fit)
        .clipShape(shape)
        .contentShape(shape)
        .accessibilityElement(children: .combine)
        .modifier(FollowCamera(camera: camera, interval: .seconds(10), isNeeded: PastVideo.shared.position == nil))
    }

    private func label(_ status: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(camera.name).font(isSmall ? .footnote.weight(.semibold) : .body.weight(.semibold))
            if let status { Text(status).font(isSmall ? .caption2 : .footnote) }
        }
        .lineLimit(1)
        .foregroundStyle(.white)
        .padding(isSmall ? 10 : 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Keeps the name readable over a bright picture.
        .background { LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .top, endPoint: .bottom) }
    }
}
