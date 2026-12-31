import SwiftUI

/// The sky behind the house.
struct HouseSky: View {
    let light: HouseLight

    var body: some View {
        let sky = light.sky
        LinearGradient(
            stops: [
                .init(color: sky.topColor, location: 0), .init(color: sky.middleColor, location: 0.5),
                .init(color: Color(sky.bottom), location: 1),
            ],
            startPoint: .top, endPoint: .bottom
        )
        .ignoresSafeArea()
    }
}

extension HouseLight.Sky {
    var topColor: Color { Color(top) }
    var middleColor: Color { Color(middle) }
}

private extension Color {
    init(_ color: SIMD3<Double>) { self.init(red: color.x, green: color.y, blue: color.z) }
}
