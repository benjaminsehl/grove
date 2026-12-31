import SwiftUI

extension EnvironmentValues {
    /// Goes up when someone taps the tab that is already open, which takes it back to its first page.
    @Entry var tabReturns = 0
}

/// The pages of one tab.
struct TabStack<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.tabReturns) private var returns
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) { content.clearOfTabBar() }
            .onChange(of: returns) { path = NavigationPath() }
    }
}
