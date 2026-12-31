import SwiftUI

/// The recorded time, to go through with a finger, and buttons to step from event to event. A pinch shows more time or less.
/// Under a single camera it has that camera's pictures, and can cut out a clip.
struct CameraTimeline: View {
    /// Since when there are recordings.
    let start: Date
    var camera: Camera?

    @Environment(HouseStore.self) private var store
    @AppStorage(EventFilter.key) private var filter = EventFilter()
    @State private var secondsPerPoint = 24.0
    @State private var width = 0.0
    /// The moment in the middle when a finger came down.
    @State private var grabbed: Date?
    @GestureState private var pinch = 1.0
    @State private var cut: ClipCut?
    /// The strip stands still while a clip is cut.
    @State private var cutView: TimelineScale?
    @State private var edge: ClipCut.Edge?
    private let video = PastVideo.shared

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = max(context.date, start), end = max(store.history.recordings.end(of: camera?.id, at: now), start), shown = video.position ?? now
            let scale = cutView ?? TimelineScale(middle: shown, width: width, secondsPerPoint: TimelineScale.limited(secondsPerPoint / pinch))
            VStack(spacing: 6) {
                title(at: shown)
                TimelineStrip(scale: scale, recorded: start...end, events: events, camera: camera?.id, cut: cut)
                    .contentShape(.rect)
                    .gesture(dragging(on: scale).simultaneously(with: pinching))
                    .simultaneousGesture(SpatialTapGesture().onEnded { tap(at: scale.date(at: $0.location.x), within: 22 * scale.secondsPerPoint) })
                    .accessibilityElement()
                    .accessibilityLabel("Timeline")
                    .accessibilityValue(video.position == nil ? "Live" : spoken(shown))
                    .accessibilityAdjustableAction { direction in
                        if direction == .increment { goToNext(after: shown) } else { goToPrevious(before: shown) }
                    }
                if let cut, let camera { cutControls(cut, of: camera) } else { controls(at: shown) }
            }
        }
        .onGeometryChange(for: Double.self) { $0.size.width } action: { width = $0 }
        .onChange(of: camera?.id) { endCut() }
        .onChange(of: video.position) { _, position in
            // A clip plays again and again while it is cut.
            if let cut, edge == nil, position.map({ $0 >= cut.time.end }) ?? true { video.show(cut.time.start) }
        }
        .sensoryFeedback(.selection, trigger: events.event(at: video.position ?? .distantFuture)?.id)
    }

    private var allEvents: [CameraEvent] {
        camera.map { store.history.recordings.events(on: $0.id) } ?? store.history.recordings.events
    }

    private var events: [CameraEvent] { allEvents.filter { filter.shows($0.kind) } }

    // MARK: Words and buttons

    @ViewBuilder
    private func title(at shown: Date) -> some View {
        Group {
            if let cut {
                Text(Duration.seconds(cut.time.duration.rounded()).formatted(.units(allowed: [.minutes, .seconds], width: .narrow)))
            } else if video.position == nil {
                Text("Live").foregroundStyle(.ember)
            } else {
                Text(shown.formatted(date: .omitted, time: secondsPerPoint < 6 ? .standard : .shortened))
            }
        }
        .font(.subheadline.weight(.semibold).monospacedDigit())
    }

    private func controls(at shown: Date) -> some View {
        ZStack {
            HStack(spacing: 4) {
                let kinds = CameraEvent.Kind.allCases.filter { kind in allEvents.contains { $0.kind == kind } }
                if kinds.count > 1 { EventFilterMenu(kinds: kinds, filter: $filter).frame(width: 44, height: 44) }
                if camera != nil, video.position != nil {
                    button("Cut a clip", "scissors") { startCut(at: shown) }
                }
                Spacer()
                if video.position != nil {
                    Button { video.show(nil) } label: {
                        Text("Live")
                            .font(.subheadline.weight(.semibold))
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(.rect)
                    }
                }
            }
            HStack(spacing: 14) {
                button("Previous event", "backward.end.fill") { goToPrevious(before: shown) }
                    .disabled(events.previous(before: shown) == nil)
                if video.position != nil {
                    button(video.isPaused ? "Play" : "Pause", video.isPaused ? "play.fill" : "pause.fill") { video.pause(!video.isPaused) }
                        .font(.title2)
                }
                button("Next event", "forward.end.fill") { goToNext(after: shown) }
                    .disabled(video.position == nil)
            }
        }
        .labelStyle(.iconOnly)
        .padding(.horizontal)
    }

    private func cutControls(_ cut: ClipCut, of camera: Camera) -> some View {
        let clip = store.history.clip(from: camera, during: cut.time)
        return HStack {
            button("Cancel", "xmark") { endCut() }
            Spacer()
            ShareLink(item: clip, preview: SharePreview(clip.title)) { Label("Share", systemImage: "square.and.arrow.up") }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
        }
        .labelStyle(.iconOnly)
        .frame(minHeight: 44)
        .padding(.horizontal)
    }

    private func button(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: symbol).frame(width: 44, height: 44).contentShape(.rect) }
    }

    /// Such as "Person, 4:12 PM".
    private func spoken(_ date: Date) -> String {
        let time = date.formatted(date: Calendar.current.isDateInToday(date) ? .omitted : .abbreviated, time: .shortened)
        return [events.event(at: date)?.kind.name, time].compactMap(\.self).joined(separator: ", ")
    }

    // MARK: Fingers

    private func dragging(on scale: TimelineScale) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { drag in
                // Two fingers only zoom.
                guard pinch == 1 else { return }
                if cut != nil { return moveEdge(from: drag.startLocation.x, to: drag.location.x, on: scale) }
                let from = grabbed ?? scale.middle
                grabbed = from
                video.scrub(to: limited(from - drag.translation.width * scale.secondsPerPoint))
            }
            .onEnded { _ in
                grabbed = nil
                edge = nil
                if let cut { video.show(cut.time.start) } else { video.show(video.position) }
            }
    }

    private var pinching: some Gesture {
        MagnifyGesture()
            .updating($pinch) { value, pinch, _ in if cut == nil { pinch = value.magnification } }
            .onEnded { if cut == nil { secondsPerPoint = TimelineScale.limited(secondsPerPoint / $0.magnification) } }
    }

    private func tap(at date: Date, within margin: TimeInterval) {
        guard cut == nil else { return }
        let nearest = events.min { abs($0.time.start.timeIntervalSince(date)) < abs($1.time.start.timeIntervalSince(date)) }
        if let nearest, abs(nearest.time.start.timeIntervalSince(date)) < margin { show(nearest) } else { video.show(limited(date)) }
    }

    private func limited(_ date: Date) -> Date { min(max(date, start), .now) }

    // MARK: Events

    private func goToPrevious(before date: Date) {
        if let event = events.previous(before: date) { show(event) }
    }

    /// After the last event comes live video.
    private func goToNext(after date: Date) {
        if let event = events.next(after: date) { show(event) } else { video.show(nil) }
    }

    private func show(_ event: CameraEvent) {
        video.show(max(event.lead, start))
    }

    // MARK: Cutting a clip

    private func startCut(at date: Date) {
        let cut = ClipCut(around: date, event: events.event(at: date), in: start...max(.now, start))
        cutView = TimelineScale(middle: cut.time.start + cut.time.duration / 2, width: width, secondsPerPoint: cut.scale(in: width))
        self.cut = cut
        video.show(cut.time.start)
    }

    private func moveEdge(from down: Double, to position: Double, on scale: TimelineScale) {
        guard var cut else { return }
        let edge = edge ?? (abs(down - scale.position(of: cut.time.start)) < abs(down - scale.position(of: cut.time.end)) ? .start : .end)
        self.edge = edge
        cut.move(edge, to: scale.date(at: position), in: start...max(.now, start))
        self.cut = cut
        video.scrub(to: edge == .start ? cut.time.start : cut.time.end)
    }

    private func endCut() {
        (cut, cutView, edge) = (nil, nil, nil)
    }
}
