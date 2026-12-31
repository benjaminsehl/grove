import SwiftUI

/// Rain, snow and fog around the house.
struct HouseWeather: View {
    let light: HouseLight
    /// Solid where there is air above the ground, and clear where the house stands.
    let air: UIImage
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        ZStack {
            if light.isFoggy { light.sky.middleColor.opacity(0.55) }
            if let falling = light.falling, !reducesMotion { FallingWeather(falling: falling, isDark: light.isDark) }
        }
        .mask { Image(uiImage: air).resizable() }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Drops or flakes that appear anywhere, fall for a while and land.
private struct FallingWeather: UIViewRepresentable {
    let falling: Outdoors.Falling
    let isDark: Bool

    func makeUIView(context: Context) -> EmitterView { EmitterView() }

    func updateUIView(_ view: EmitterView, context: Context) { view.show(falling, isDark: isDark) }

    final class EmitterView: UIView {
        override class var layerClass: AnyClass { CAEmitterLayer.self }

        private var shown: (falling: Outdoors.Falling, isDark: Bool, size: CGSize)?
        private var wanted: (falling: Outdoors.Falling, isDark: Bool)?

        func show(_ falling: Outdoors.Falling, isDark: Bool) {
            wanted = (falling, isDark)
            setNeedsLayout()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            guard let wanted, let emitter = layer as? CAEmitterLayer, !bounds.isEmpty else { return }
            // Setting the cells again would start the weather all over.
            if let shown, shown == (wanted.falling, wanted.isDark, bounds.size) { return }
            shown = (wanted.falling, wanted.isDark, bounds.size)
            emitter.emitterShape = .rectangle
            emitter.emitterMode = .surface
            emitter.emitterPosition = CGPoint(x: bounds.midX, y: bounds.midY)
            emitter.emitterSize = bounds.size
            emitter.emitterCells = [
                wanted.falling == .snow ? flake(isDark: wanted.isDark) : drop(isHeavy: wanted.falling == .heavyRain, isDark: wanted.isDark),
            ]
        }

        /// How many land each second depends on how large the picture is, and the size of one on the scale of the house.
        private var area: Float { Float(bounds.width * bounds.height / 100_000) }
        private var scale: CGFloat { bounds.width / 620 }

        private func flake(isDark: Bool) -> CAEmitterCell {
            let cell = cell(Self.flake, alpha: isDark ? 0.75 : 0.95)
            cell.birthRate = 20 * area
            cell.lifetime = 3
            cell.lifetimeRange = 1
            cell.velocity = 34 * scale
            cell.velocityRange = 14 * scale
            cell.emissionLongitude = .pi * 0.54
            cell.emissionRange = 0.5
            cell.scale = 0.36 * scale
            cell.scaleRange = 0.2 * scale
            // It gets farther away on its way down.
            cell.scaleSpeed = -0.04 * scale
            return cell
        }

        private func drop(isHeavy: Bool, isDark: Bool) -> CAEmitterCell {
            let cell = cell(Self.drop, alpha: (isDark ? 0.3 : 0.5) * (isHeavy ? 1.2 : 1))
            cell.birthRate = (isHeavy ? 110 : 50) * area
            cell.lifetime = 0.3
            cell.lifetimeRange = 0.1
            cell.velocity = 420 * scale
            cell.velocityRange = 60 * scale
            cell.emissionLongitude = .pi * 0.53
            cell.scale = 0.5 * scale
            cell.scaleRange = 0.12 * scale
            return cell
        }

        private func cell(_ picture: UIImage, alpha: CGFloat) -> CAEmitterCell {
            let cell = CAEmitterCell()
            cell.contents = picture.cgImage
            cell.contentsScale = picture.scale
            cell.color = UIColor(white: 1, alpha: alpha).cgColor
            return cell
        }

        /// A soft dot.
        private static let flake = UIGraphicsImageRenderer(size: CGSize(width: 12, height: 12)).image { context in
            let colors = [UIColor.white.cgColor, UIColor.white.cgColor, UIColor.white.withAlphaComponent(0).cgColor] as CFArray
            guard let fade = CGGradient(colorsSpace: nil, colors: colors, locations: [0, 0.4, 1]) else { return }
            let middle = CGPoint(x: 6, y: 6)
            context.cgContext.drawRadialGradient(fade, startCenter: middle, startRadius: 0, endCenter: middle, endRadius: 6, options: [])
        }

        /// A thin line, leaning the way it falls.
        private static let drop = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 40)).image { context in
            context.cgContext.setStrokeColor(UIColor(red: 0.86, green: 0.91, blue: 0.97, alpha: 1).cgColor)
            context.cgContext.setLineWidth(2)
            context.cgContext.setLineCap(.round)
            context.cgContext.strokeLineSegments(between: [CGPoint(x: 5.9, y: 2), CGPoint(x: 2.1, y: 38)])
        }
    }
}
