import SwiftUI

/// Draws the recorded time as a band with round times below. What was noticed is on the band, with a sign above it.
/// The band has the light of each time of day, or lies clear over one camera's pictures.
struct TimelineStrip: View {
    let scale: TimelineScale
    let recorded: ClosedRange<Date>
    let events: [CameraEvent]
    let camera: Camera.ID?
    let cut: ClipCut?
    @Environment(HouseStore.self) private var store

    private static let signs = 28.0
    private static let band = 44.0
    private static let pictureWidth = 60.0
    static let height = signs + band + 20

    private var bandStart: Double { max(scale.position(of: recorded.lowerBound), -20) }
    private var bandEnd: Double { min(scale.position(of: recorded.upperBound), scale.width + 20) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let camera { pictures(from: camera) }
            Canvas { context, _ in
                if bandEnd > bandStart, camera == nil { drawDaylight(in: context) }
                for event in events { draw(event, in: context) }
                drawSigns(in: context)
                for mark in scale.marks() { draw(mark, in: context) }
                if let cut { draw(cut, in: context) }
                let middle = CGRect(x: scale.width / 2 - 1.5, y: Self.signs - 3, width: 3, height: Self.band + 6)
                if cut == nil { context.fill(Path(roundedRect: middle, cornerRadius: 1.5), with: .color(.primary)) }
            }
        }
        .frame(height: Self.height)
        .clipped()
    }

    private func pictures(from camera: Camera.ID) -> some View {
        let pictures = scale.pictures(about: Self.pictureWidth, within: recorded)
        return ZStack(alignment: .topLeading) {
            Color.clear
            ForEach(pictures.moments, id: \.self) { moment in
                StripPicture(camera: camera, moment: max(moment, recorded.lowerBound))
                    .frame(width: pictures.width, height: Self.band)
                    .clipped()
                    .offset(x: scale.position(of: moment), y: Self.signs)
            }
        }
        .mask(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 10)
                .frame(width: max(bandEnd - bandStart, 0), height: Self.band)
                .offset(x: bandStart, y: Self.signs)
        }
    }

    private func drawDaylight(in context: GraphicsContext) {
        let band = CGRect(x: bandStart, y: Self.signs, width: bandEnd - bandStart, height: Self.band)
        var context = context
        context.clip(to: Path(roundedRect: band, cornerRadius: 10))
        for x in stride(from: bandStart, to: bandEnd, by: 4) {
            let light = Daylight(at: scale.date(at: x), sunrise: store.house?.sunrise, sunset: store.house?.sunset)
            context.fill(Path(CGRect(x: x, y: Self.signs, width: 4.5, height: Self.band)), with: .color(light.color))
        }
    }

    private func draw(_ event: CameraEvent, in context: GraphicsContext) {
        // Wide enough to see from far out.
        let width = max(4, event.time.duration / scale.secondsPerPoint), start = scale.position(of: event.time.start)
        guard start + width > 0, start < scale.width else { return }
        let bar = camera == nil
            ? CGRect(x: start, y: Self.signs + 7, width: width, height: Self.band - 14)
            : CGRect(x: start, y: Self.signs + Self.band - 5, width: width, height: 5)
        context.fill(Path(roundedRect: bar, cornerRadius: 2), with: .color(event.kind.color))
    }

    /// The newest ones first, and only where there is room.
    private func drawSigns(in context: GraphicsContext) {
        guard cut == nil else { return }
        var last = Double.infinity
        for event in events.reversed() {
            let x = scale.position(of: event.time.start)
            guard x > -14, x < scale.width + 14, last - x > 26 else { continue }
            last = x
            let circle = CGRect(x: x - 11, y: 1, width: 22, height: 22)
            context.fill(Path(ellipseIn: circle), with: .color(event.kind.color))
            context.draw(Text(Image(systemName: event.kind.symbol)).font(.system(size: 11, weight: .semibold)).foregroundStyle(.black), at: CGPoint(x: x, y: 12))
        }
    }

    private func draw(_ mark: Date, in context: GraphicsContext) {
        let isMidnight = mark == Calendar.current.startOfDay(for: mark)
        let style: Date.FormatStyle = isMidnight ? .dateTime.month(.abbreviated).day()
            : scale.marksSeconds ? .dateTime.hour().minute().second() : .dateTime.hour().minute()
        context.draw(
            Text(mark.formatted(style)).font(.caption2).foregroundStyle(.secondary),
            at: CGPoint(x: scale.position(of: mark), y: Self.signs + Self.band + 11)
        )
    }

    /// A frame around the part to share, with a handle at each end.
    private func draw(_ cut: ClipCut, in context: GraphicsContext) {
        let start = scale.position(of: cut.time.start), end = scale.position(of: cut.time.end)
        for outside in [CGRect(x: 0, y: Self.signs, width: start, height: Self.band), CGRect(x: end, y: Self.signs, width: scale.width - end, height: Self.band)] {
            context.fill(Path(outside), with: .color(.backdrop.opacity(0.7)))
        }
        let inside = CGRect(x: start, y: Self.signs, width: end - start, height: Self.band)
        var frame = Path(roundedRect: inside.insetBy(dx: -14, dy: -4), cornerRadius: 11)
        frame.addRect(inside)
        context.fill(frame, with: .color(.glow), style: FillStyle(eoFill: true))
        for x in [start - 7, end + 7] {
            context.fill(Path(roundedRect: CGRect(x: x - 1.25, y: Self.signs + Self.band / 2 - 8, width: 2.5, height: 16), cornerRadius: 1.25), with: .color(.black))
        }
    }
}

/// One picture of the filmstrip.
private struct StripPicture: View {
    let camera: Camera.ID
    let moment: Date
    @Environment(HouseStore.self) private var store
    @State private var picture: UIImage?

    var body: some View {
        Color.card
            .overlay { if let picture { Image(uiImage: picture).resizable().scaledToFill() } }
            .task(id: camera) {
                picture = nil
                // Not worth it for one that only rushes past.
                try? await Task.sleep(for: .milliseconds(120))
                guard !Task.isCancelled else { return }
                picture = await PastPictures.shared.small(of: camera, at: moment, from: store.history)
            }
    }
}

private extension Daylight {
    /// The sky at that time, dimmed to go behind the events.
    var color: Color {
        func mixed(_ day: Double, _ dusk: Double, _ night: Double) -> Double { day * self.day + dusk * self.dusk + night * self.night }
        return Color(red: mixed(0.40, 0.41, 0.09), green: mixed(0.50, 0.30, 0.12), blue: mixed(0.56, 0.38, 0.19))
    }
}
