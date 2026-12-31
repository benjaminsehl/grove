import SwiftUI

/// The lines of a tab's icon, on a square of 24 by 24.
struct IconPaths {
    static let size: CGFloat = 24

    /// The parts that fill in.
    let outline: Path
    /// Drawn inside the outline, and cut out of it once it is filled.
    let detail: Path
    /// How far the fill has spread from the middle.
    let spread: Path

    init(tab: AppTab, fill: Double) {
        let reach = 17 * max(fill, 0)
        spread = Path(ellipseIn: CGRect(x: 12 - reach, y: 12 - reach, width: reach * 2, height: reach * 2))
        switch tab {
        case .home:
            outline = Self.polygon([(12, 2.6), (20.5, 9.8), (20.5, 20.5), (3.5, 20.5), (3.5, 9.8)], radius: 2.6)
            detail = Self.line(from: (9, 16.2), to: (15, 16.2))
        case .cameras:
            var camera = Path(roundedRect: CGRect(x: 2.2, y: 6, width: 12.6, height: 12), cornerRadius: 3.6)
            camera.addPath(Self.polygon([(18.2, 10.6), (21.8, 8), (21.8, 16), (18.2, 13.4)], radius: 0.8))
            outline = camera
            detail = Path(ellipseIn: CGRect(x: 5.9, y: 9.4, width: 0.6, height: 0.6))
        case .climate:
            outline = Self.thermometer
            // Rises as the icon fills.
            var mercury = Self.line(from: (12, 13 - 6.4 * fill), to: (12, 16.5))
            mercury.addEllipse(in: CGRect(x: 10.9, y: 15.4, width: 2.2, height: 2.2))
            detail = mercury
        case .media:
            outline = Path(ellipseIn: CGRect(x: 2.5, y: 2.5, width: 19, height: 19))
            detail = Self.polygon([(10, 8.4), (15.8, 12), (10, 15.6)], radius: 0.6)
        }
    }

    private static var thermometer: Path {
        Path { path in
            path.addArc(center: CGPoint(x: 12, y: 6), radius: 3.5, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            // Meets the sides of the tube.
            path.addArc(center: CGPoint(x: 12, y: 16.5), radius: 5, startAngle: .degrees(-45.57), endAngle: .degrees(225.57), clockwise: false)
            path.closeSubpath()
        }
    }

    private static func line(from start: (CGFloat, CGFloat), to end: (CGFloat, CGFloat)) -> Path {
        Path { path in
            path.move(to: CGPoint(x: start.0, y: start.1))
            path.addLine(to: CGPoint(x: end.0, y: end.1))
        }
    }

    /// Starts halfway along the last side, so every corner gets rounded.
    private static func polygon(_ corners: [(CGFloat, CGFloat)], radius: CGFloat) -> Path {
        let points = corners.map { CGPoint(x: $0.0, y: $0.1) }
        return Path { path in
            guard let first = points.first, let last = points.last else { return }
            path.move(to: CGPoint(x: (first.x + last.x) / 2, y: (first.y + last.y) / 2))
            for (point, next) in zip(points, points.dropFirst() + [first]) {
                path.addArc(tangent1End: point, tangent2End: next, radius: radius)
            }
            path.closeSubpath()
        }
    }
}
