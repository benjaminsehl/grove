import SwiftUI

extension View {
    /// Puts round buttons in the lower corners of the screen, and keeps the page above them. The system's own bar paints
    /// its buttons in the app's color, symbol and all.
    func corners<Buttons: View>(@ViewBuilder _ buttons: () -> Buttons) -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .bottom, spacing: 4) {
                HStack(spacing: 6, content: buttons)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 12)
            }
            .ignoresSafeArea(edges: .bottom)
    }
}
