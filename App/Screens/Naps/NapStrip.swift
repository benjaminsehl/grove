import SwiftUI

/// The day as one bar, with its naps in it. The one that still goes on is lit. The bar has holes where the camera was away.
struct NapStrip: View {
    let day: NapDay
    let now: Date

    var body: some View {
        GeometryReader { space in
            Rectangle()
                .fill(.button)
                .overlay {
                    ForEach(day.missing, id: \.start) { hole in
                        let place = day.place(of: hole)
                        Rectangle()
                            .frame(width: space.size.width * (place.upperBound - place.lowerBound))
                            .position(x: space.size.width * (place.lowerBound + place.upperBound) / 2, y: space.size.height / 2)
                            .blendMode(.destinationOut)
                    }
                }
                .compositingGroup()
            ForEach(day.naps) { nap in
                let place = day.place(of: nap.time(at: now))
                Capsule()
                    .fill(nap.woke == nil ? .glow : .window)
                    .frame(width: max(4, space.size.width * (place.upperBound - place.lowerBound)))
                    .offset(x: space.size.width * place.lowerBound)
            }
        }
        .frame(height: 16)
        .clipShape(.capsule)
        .accessibilityHidden(true)
    }
}
