import SwiftUI

/// Which floor is in view, from the top of the house down. A tap on another one goes there.
struct FloorMarker: View {
    let floors: [Floor]
    @Binding var floor: Floor.ID

    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            ForEach(floors) { item in
                let isShown = item.id == floor
                Button { floor = item.id } label: {
                    HStack(spacing: 5) {
                        Text(item.name)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.primary.opacity(isShown ? 1 : 0.7))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            // The house can be any color behind it.
                            .background(.label, in: .capsule)
                        Capsule()
                            .fill(isShown ? AnyShapeStyle(.ember) : AnyShapeStyle(.tertiary))
                            .frame(width: 3, height: isShown ? 24 : 12)
                    }
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isShown ? .isSelected : [])
            }
        }
        .animation(.smooth(duration: 0.25), value: floor)
    }
}

#Preview {
    @Previewable @State var floor = "main"
    FloorMarker(floors: House.demo.picturedFloors, floor: $floor).padding()
}
