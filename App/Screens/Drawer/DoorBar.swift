import SwiftUI

/// A door in one row. Locked, the row is the slide that unlocks it. Otherwise it has a button to lock it.
struct DoorBar: View {
    let door: Door
    @Environment(HouseStore.self) private var store

    var body: some View {
        let isMoving = store.isPending(door.id), isLive = store.status == .live
        if door.state == .locked, !isMoving {
            UnlockSlide(name: door.name) { store.unlock(door) }.disabled(!isLive)
        } else {
            ControlBar(
                symbol: door.symbol(isMoving: isMoving), name: door.name,
                // The line at the top of the screen says since when it is unlocked.
                detail: door.state == .unlocked && !isMoving ? nil : door.status(isMoving: isMoving), needsYou: true
            ) {
                if !isMoving, door.state != .unreachable { lock.disabled(!isLive) }
            }
            // A jammed lock can be anywhere, so it can go both ways.
            if door.state == .jammed, !isMoving { UnlockSlide(name: "Unlock") { store.unlock(door) }.disabled(!isLive) }
        }
    }

    private var lock: some View {
        Button("Lock") { store.lock(door) }
            .font(.callout.weight(.semibold))
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .tint(.glow)
            .foregroundStyle(.black)
    }
}

/// The lock slides all the way across the row to unlock, so a stray touch can't open the house.
private struct UnlockSlide: View {
    let name: String
    let onUnlock: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    @State private var offset: CGFloat = 0

    private static let knob: CGFloat = 56
    private static let margin: CGFloat = 4

    var body: some View {
        GeometryReader { proxy in
            let travel = proxy.size.width - Self.knob - Self.margin * 2
            ZStack(alignment: .leading) {
                HStack {
                    Text(name).font(.callout.weight(.semibold)).lineLimit(1)
                    Spacer()
                    arrows
                }
                .padding(.leading, Self.knob + 16)
                .padding(.trailing, 20)
                .opacity(1 - offset / max(travel, 1))
                Image(systemName: "lock.fill")
                    .font(.title3)
                    .frame(width: Self.knob, height: Self.knob)
                    .background(.wall, in: .rect(cornerRadius: 16))
                    .offset(x: offset)
                    // Going up or down is left for the drawer.
                    .gesture(SidewaysDrag { offset = min(max(offset + $0, 0), travel) } onEnd: { isDone in
                        if isDone, isEnabled, offset > travel * 0.9 { onUnlock() }
                        withAnimation(.snappy) { offset = 0 }
                    })
                    .padding(Self.margin)
            }
        }
        .frame(height: DrawerSize.row)
        .cardBackground()
        .opacity(isEnabled ? 1 : 0.5)
        .accessibilityElement()
        .accessibilityLabel("\(name), locked")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: "Unlock") { if isEnabled { onUnlock() } }
    }

    private var arrows: some View {
        HStack(spacing: 2) {
            ForEach([0.3, 0.6, 1], id: \.self) { Image(systemName: "chevron.right").opacity($0) }
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.secondary)
    }
}
