import SwiftUI

/// Connects the app to a Home Assistant server. Until then it shows the demo house.
struct SignInForm: View {
    @Environment(Session.self) private var session
    @State private var address = "homeassistant.local:8123"
    @State private var awayAddress = ""
    @State private var token = ""
    @State private var problem: String?
    @State private var isConnecting = false

    var body: some View {
        Form {
            Section {
                Group {
                    TextField("Address at home", text: $address)
                    TextField("Address away from home (optional)", text: $awayAddress)
                }
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                SecureField("Access token", text: $token)
                Button(isConnecting ? "Connecting" : "Connect") {
                    Task { await connect() }
                }
                .disabled(isConnecting || token.isEmpty)
            } footer: {
                Text(problem ?? "Create the token in Home Assistant, under your profile, Security. With Tailscale, the away address ends in ts.net.")
            }
            .listRowBackground(Color.card)
        }
        .pageBackdrop()
        .navigationTitle("Home Assistant")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func connect() async {
        guard let server = Server(address: address, awayAddress: awayAddress, token: token) else {
            problem = "That address doesn’t look right."
            return
        }
        isConnecting = true
        defer { isConnecting = false }
        do {
            try await session.connect(to: server)
        } catch {
            problem = error.localizedDescription
        }
    }
}
