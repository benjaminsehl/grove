import SafariServices
import SwiftUI

/// Signs in on the maker's own page. The setup goes on by itself afterwards.
struct WebSignIn: View {
    let page: URL
    @State private var isOpen = false

    var body: some View {
        Button("Sign in") { isOpen = true }
            .buttonStyle(.borderedProminent)
            .sheet(isPresented: $isOpen) { WebPage(url: page).ignoresSafeArea() }
    }
}

private struct WebPage: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController { SFSafariViewController(url: url) }
    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
