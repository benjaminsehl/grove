import SwiftUI

/// The face of a round button in a lower corner.
struct CornerSymbol: View {
    let symbol: String
    var isOn = false

    var body: some View {
        let image = Image(systemName: symbol).font(.system(size: 17, weight: .semibold)).frame(width: 38, height: 38)
        ZStack {
            if isOn {
                image.foregroundStyle(.black).background(.glow, in: .circle)
            } else {
                image.foregroundStyle(.white).glassEffect(in: .circle)
            }
        }
        .contentShape(Circle().inset(by: -6))
    }
}
