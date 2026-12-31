import SwiftUI

/// Lights as a bar that is as full as they are bright. Dragging sideways anywhere on it dims them, from where they are.
struct LightBar: View {
    let name: String
    /// What VoiceOver calls it, if not the lights of its name.
    var spokenName: String?
    let lights: [Light]
    let status: String
    /// What its name opens, if anything.
    var page: HomePage?
    /// What its name does instead of opening a page.
    var onOpen: (() -> Void)?
    var height = DrawerSize.row
    let onTap: () -> Void
    @Environment(HouseStore.self) private var store
    @State private var drag: LightDrag?
    /// Where the finger has brought it. The lights only follow in whole percents.
    @State private var draft: Double?
    @State private var width: CGFloat = 0

    var body: some View {
        let level = draft ?? brightness
        ZStack(alignment: .leading) {
            label(level).foregroundStyle(isLit ? .primary : .secondary)
            label(level)
                .foregroundStyle(.black)
                .background(.glow)
                .mask(alignment: .leading) { Rectangle().frame(width: width * level) }
        }
        .frame(height: height)
        .cardBackground()
        .clipShape(.rect(cornerRadius: 20))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .contentShape(.rect)
        .onTapGesture(perform: onTap)
        .gesture(SidewaysDrag(onMove: follow) { _ in end() })
        .opacity(isReachable ? 1 : 0.5)
        .disabled(!isReachable)
        .sensoryFeedback(.selection, trigger: isLit)
        .accessibilityElement()
        .accessibilityLabel(spokenName ?? "\(name) lights")
        .accessibilityValue(status)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, onTap)
        .accessibilityAdjustableAction { direction in
            guard canDim else { return }
            move(by: direction == .increment ? 0.1 : -0.1)
            end()
        }
        .overlay(alignment: .leading) { link }
        .onDisappear(perform: end)
    }

    private func label(_ level: Double) -> some View {
        HStack(spacing: 6) {
            title
            if opens { Image(systemName: "chevron.right").font(.caption.weight(.semibold)) }
            Spacer(minLength: 4)
            Text(draft.map { $0 > 0 ? $0.percent : "Off" } ?? status).monospacedDigit().lineLimit(1).layoutPriority(1)
        }
        .font(.callout.weight(.semibold))
        .minimumScaleFactor(0.8)
        .padding(.horizontal, 16)
        .frame(maxHeight: .infinity)
    }

    private var title: some View { Text(name).font(.callout.weight(.semibold)).lineLimit(2).multilineTextAlignment(.leading) }

    private var opens: Bool { page != nil || onOpen != nil }

    /// Lies over the name, so the rest of the bar can do something else.
    @ViewBuilder
    private var link: some View {
        if opens {
            Group {
                if let page {
                    NavigationLink(value: page) { cover }
                } else if let onOpen {
                    Button(action: onOpen) { cover }
                }
            }
            .buttonStyle(.plain)
            // Leaves the end of a narrow bar for switching it.
            .frame(maxWidth: width * 0.7, alignment: .leading)
            .frame(height: height)
            .gesture(SidewaysDrag(onMove: follow) { _ in end() })
            .accessibilityLabel("Open \(name)")
        }
    }

    private var cover: some View {
        title
            .hidden()
            .padding(.leading, 16)
            .padding(.trailing, 28)
            .frame(maxHeight: .infinity)
            .contentShape(.rect)
    }

    private var isLit: Bool { lights.contains(where: \.state.isOn) }
    private var isReachable: Bool { lights.contains { $0.state != .unreachable } }
    private var canDim: Bool { lights.contains { $0.isDimmable && $0.state != .unreachable } }

    /// The average of the lights that are on.
    private var brightness: Double {
        let lit = lights.filter(\.state.isOn).map { $0.state.brightness ?? 1 }
        return lit.isEmpty ? 0 : lit.reduce(0, +) / Double(lit.count)
    }

    private func follow(_ distance: CGFloat) {
        if canDim, width > 0 { move(by: distance / width) }
    }

    private func move(by change: Double) {
        let level = min(max((draft ?? brightness) + change, 0), 1)
        draft = level
        let drag = drag ?? LightDrag(lights, in: store)
        self.drag = drag
        drag.move(to: level)
    }

    private func end() {
        drag?.end()
        drag = nil
        draft = nil
    }
}
