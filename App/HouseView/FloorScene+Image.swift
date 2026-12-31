import SwiftUI

extension FloorScene {
    /// The floor's picture with the light of its rooms, as one image on a color.
    @MainActor
    func lit(for rooms: [Space.ID: Room], car: Car?, in light: HouseLight, on back: Color) async -> CGImage? {
        let photos = await FloorPhotos.photos(of: self, in: light).mapValues(\.image.image)
        guard let base = photos[base] else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let whole = CGRect(origin: .zero, size: size), toPicture = CGAffineTransform(scaleX: size.width, y: size.height)
            UIColor(back).setFill()
            context.fill(whole)
            context.cgContext.beginTransparencyLayer(auxiliaryInfo: nil)
            base.draw(in: whole)
            let parked = car?.isInGarage == true ? self.car : nil
            if let parked { photos[url(of: parked.file)]?.draw(in: parked.frame.applying(toPicture)) }
            UIColor(Color.nightfall.opacity(Nightfall.shade * light.darkness)).setFill()
            context.fill(whole, blendMode: .normal)
            if let parked, car?.charging == .charging {
                photos[url(of: parked.charging.file)]?
                    .draw(in: parked.charging.frame.applying(toPicture), blendMode: .plusLighter, alpha: 1)
            }
            for space in spaces {
                for glow in space.glows ?? [] {
                    guard let photo = photos[url(of: glow.file)] else { continue }
                    let lamp = space.light(of: glow, in: rooms[space.id]), level = lamp.level * Nightfall.lampShare(in: light.darkness)
                    photo.tinted(lamp.color).draw(in: glow.frame.applying(toPicture), blendMode: .plusLighter, alpha: level)
                }
            }
            // The same cut-out as on the first screen.
            base.draw(in: whole, blendMode: .destinationIn, alpha: 1)
            context.cgContext.endTransparencyLayer()
        }.cgImage
    }
}

private extension UIImage {
    /// The same picture in the light of a colored lamp.
    func tinted(_ color: SIMD3<Double>) -> UIImage {
        if color.min() > 0.999 || color.max() == 0 { return self }
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            draw(at: .zero)
            UIColor(red: color.x, green: color.y, blue: color.z, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size), blendMode: .multiply)
            draw(at: .zero, blendMode: .destinationIn, alpha: 1)
        }
    }
}
