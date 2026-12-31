import AuthenticationServices
import SwiftUI

/// Signs in to Spotify on Spotify's own page.
struct SpotifySignInCard: View {
    @Environment(SpotifyAccount.self) private var spotify
    @Environment(\.webAuthenticationSession) private var webAuthentication
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let problem { Text(problem).foregroundStyle(.secondary) }
            Button { Task { await signIn() } } label: {
                Text("Sign in to Spotify")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.backdrop)
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardBackground()
    }

    private func signIn() async {
        let signIn = SpotifySignIn()
        guard let url = signIn.url else { return }
        do {
            let callback = try await webAuthentication.authenticate(
                using: url, callback: .customScheme(SpotifyApp.callbackScheme), additionalHeaderFields: [:]
            )
            try await spotify.finish(signIn, with: callback)
        } catch {
            // Closing Spotify's page isn't a problem.
            let isClosed = (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin
            problem = isClosed ? nil : error.localizedDescription
        }
    }
}
