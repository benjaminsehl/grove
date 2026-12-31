import SwiftUI

/// Controls in a drawer over the bottom of a picture. Closed, it shows its first part. Pulled up, it is as tall as all that
/// it holds, and only scrolls once it fills the screen.
///
/// No tap may put a control under the finger, or a second tap would use it. So it closes when it is about something else,
/// and only a pull opens it.
struct PullDrawer<First: View, More: View>: View {
    /// What it is about, such as a room.
    let subject: String?
    /// The height of the screen it can fill.
    let space: CGFloat
    /// The height of what it shows when closed.
    @Binding var firstHeight: CGFloat
    /// Whether it is pulled up until someone closes it. This can change with the screen's size, which isn't right at first.
    let startsOpen: Bool
    /// Whether what it holds moves, so that touches would land on the wrong thing.
    var isMoving = false
    /// Where a tap on the handle or a pull down goes from the closed drawer.
    var exit: DrawerExit?
    let first: (DrawerTouch) -> First
    let more: (DrawerTouch) -> More
    @Environment(\.dismiss) private var dismiss
    @State private var isOpen = false
    @State private var contentHeight: CGFloat = 0
    /// Whether what it holds was just replaced. Until it stands still, touches on it do nothing.
    @State private var isYielding = false
    @State private var position = ScrollPosition(edge: .top)
    /// How far a finger has pulled it up since it landed.
    @State private var pull: CGFloat = 0

    /// How much longer a quick pull goes on, in seconds.
    private static var glide: CGFloat { 0.2 }
    /// How far down a pull goes to leave.
    private static var farewell: CGFloat { 30 }

    init(
        subject: String?, space: CGFloat, firstHeight: Binding<CGFloat>, startsOpen: Bool = false, isMoving: Bool = false,
        exit: DrawerExit? = nil, @ViewBuilder first: @escaping (DrawerTouch) -> First, @ViewBuilder more: @escaping (DrawerTouch) -> More
    ) {
        self.subject = subject
        self.space = space
        _firstHeight = firstHeight
        self.startsOpen = startsOpen
        self.isMoving = isMoving
        self.exit = exit
        self.first = first
        self.more = more
    }

    var body: some View {
        VStack(spacing: 0) {
            handle
            content
        }
        .gesture(UprightDrag(isEnabled: !scrolls, onMove: { pull += $0 }, onEnd: settle))
        .padding(.horizontal)
        .frame(maxWidth: 560)
        .environment(\.cardsLieOnCard, true)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32, style: .continuous)
                .fill(.drawer.opacity(0.86))
                .background(.ultraThinMaterial, in: UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32, style: .continuous))
                .ignoresSafeArea(edges: .bottom)
        }
        // Gives way a little under a finger that is about to leave.
        .offset(y: canLeave ? min(max(-pull, 0) * 0.4, 24) : 0)
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape) { if isOpen || exit != nil { goBack() } else { dismiss() } }
        // Pulled up, it comes before the picture that it covers.
        .accessibilitySortPriority(isOpen ? 1 : 0)
        .onChange(of: isOpen) { if !isOpen { position.scrollTo(edge: .top) } }
        .onChange(of: startsOpen, initial: true) { isOpen = startsOpen }
        .overlay {
            // Keeps them from what lies under it as well, such as the names of the floors.
            if isYielding || isMoving { Color.clear.contentShape(.rect).onTapGesture {}.accessibilityHidden(true) }
        }
        .onChange(of: subject) {
            isYielding = true
            withAnimation(.snappy) { isOpen = false }
        }
        .task(id: subject) {
            try? await Task.sleep(for: .seconds(RoomPress.pause + 0.1))
            if !Task.isCancelled { isYielding = false }
        }
    }

    private var handle: some View {
        Capsule()
            .fill(.secondary)
            .frame(width: 38, height: 5)
            .frame(maxWidth: .infinity, minHeight: DrawerSize.handle)
            .contentShape(.rect)
            .onTapGesture(perform: goBack)
            // The way to close it when the rest scrolls.
            .gesture(UprightDrag(isEnabled: scrolls, onMove: { pull += $0 }, onEnd: settle))
            .accessibilityElement()
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(isOpen ? "Show less" : "Show more")
            .accessibilityAction { withAnimation(.snappy) { isOpen.toggle() } }
            // The handle's own button shows more or less, so leaving needs one that isn't seen.
            .overlay(alignment: .trailing) {
                if let exit {
                    Color.clear
                        .frame(width: DrawerSize.handle)
                        .allowsHitTesting(false)
                        .accessibilityElement()
                        .accessibilityAddTraits(.isButton)
                        .accessibilityLabel(exit.name)
                        .accessibilityAction(.default, exit.action)
                }
            }
    }

    private var content: some View {
        ScrollView {
            VStack(spacing: DrawerSize.gap) {
                VStack(spacing: DrawerSize.gap) { first(touch) }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { firstHeight = $0 }
                VStack(spacing: DrawerSize.gap) { more(touch) }
                    // Otherwise it would show through behind the tab bar.
                    .opacity(min(openness * 4, 1))
                    .accessibilityHidden(!isOpen)
            }
            .padding(.bottom, DrawerSize.margin)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollPosition($position)
        .scrollDisabled(!scrolls)
        .scrollIndicators(.hidden)
        .frame(height: closed + (open - closed) * openness)
        .animation(.snappy, value: firstHeight)
    }

    private var touch: DrawerTouch {
        DrawerTouch(isOpen: isOpen, drag: UprightDrag(
            isEnabled: true,
            takes: { !scrolls || abs($0.x) >= abs($0.y) },
            onMove: { if !scrolls { pull += $0 } },
            onEnd: { if !scrolls { settle(at: $0) } }
        ))
    }

    /// Closes the drawer, or leaves when it is closed already.
    private func goBack() {
        if isOpen {
            withAnimation(.snappy) { isOpen = false }
        } else {
            exit?.action()
        }
    }

    private var canLeave: Bool { exit != nil && !isOpen }
    private var scrolls: Bool { isOpen && isTooTall }
    private var isTooTall: Bool { contentHeight > space - DrawerSize.handle }
    private var open: CGFloat { min(contentHeight, max(space - DrawerSize.handle, 0)) }
    private var closed: CGFloat { min(open, firstHeight + DrawerSize.margin) }

    private func settle(at speed: CGFloat?) {
        let end = pull + (speed ?? 0) * Self.glide, half = (open - closed) / 2
        if speed != nil, canLeave, end < -Self.farewell { exit?.action() }
        withAnimation(.snappy) {
            if speed != nil { isOpen = isOpen ? end > -half : end > half }
            pull = 0
        }
    }

    /// 0 is closed and 1 is all the way open.
    private var openness: CGFloat {
        let start: CGFloat = isOpen ? 1 : 0
        return open > closed ? min(max(start + pull / (open - closed), 0), 1) : start
    }
}

/// The way out of what a drawer is about.
struct DrawerExit {
    /// What VoiceOver calls it.
    let name: String
    let action: () -> Void
}

/// What the controls in a drawer need to know about it.
struct DrawerTouch {
    let isOpen: Bool
    /// Moves the drawer from a row of buttons. A thumb often sets off sideways, and that must not press one either.
    let drag: UprightDrag
}
