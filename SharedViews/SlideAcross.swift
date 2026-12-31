import SwiftUI

/// Lets a knob follow the finger. All the way across it acts, and then it always slides back.
struct SlideAcross: ViewModifier {
    @Binding var offset: CGFloat
    let travel: CGFloat
    let onSlide: () -> Void

    func body(content: Content) -> some View {
        content
            .offset(x: offset)
            .gesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { offset = min(max($0.translation.width, 0), travel) }
                    .onEnded { _ in
                        if offset > travel * 0.9 { onSlide() }
                        withAnimation(.snappy) { offset = 0 }
                    }
            )
    }
}
