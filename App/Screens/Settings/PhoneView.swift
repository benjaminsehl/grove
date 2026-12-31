import SwiftUI

/// Turns on telling the house when this iPhone leaves and comes home, by saying whose it is.
struct PhoneView: View {
    @Environment(Presence.self) private var presence
    @Environment(Session.self) private var session
    @Environment(\.openURL) private var openURL
    @State private var people: [PhoneTracker.Person] = []
    @State private var problem: String?

    var body: some View {
        SettingsPage(title: presence.title, fact: presence.status ?? "Whose iPhone is this?", isFine: presence.isWorking) {
            Text(note)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 18)
                .padding(.bottom, 8)
            if presence.needsYou { settings }
            if presence.record != nil {
                StopButton(name: "Stop", question: "Stop telling the house?") { await presence.turnOff() }
            } else if presence.newOwner != nil {
                SettingsCard {
                    Button(action: presence.cancel) { SettingsRow(name: "Cancel", opensPage: false) }
                }
            } else if !people.isEmpty {
                SettingsCard {
                    ForEach(people) { person in
                        Button { presence.turnOn(for: person) } label: { SettingsRow(name: person.name, opensPage: false) }
                    }
                }
            }
        }
        .task(id: presence.record == nil) { await loadPeople() }
    }

    private var settings: some View {
        SettingsCard {
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            } label: {
                SettingsRow(name: "Open iPhone Settings", opensPage: false).foregroundStyle(.tint)
            }
        }
    }

    private var note: String {
        switch presence.need {
        case .always? where presence.needsYou: "Tap Location and choose Always. Otherwise this iPhone can’t say that you left while the app is closed."
        case .precise? where presence.needsYou: "Tap Location and turn on Precise Location."
        default: presence.problem ?? problem ?? explanation
        }
    }

    private var explanation: String {
        let use = "The house knows when you leave and come back. Your location goes only to Home Assistant, and only within 30 km."
        guard session.server?.awayURL == nil else { return use }
        return use + " Without an away address it may not hear that you left. To add one, disconnect and connect again."
    }

    private func loadPeople() async {
        guard presence.record == nil else { return }
        do {
            people = try await presence.people()
            problem = nil
        } catch {
            problem = error.localizedDescription
        }
    }
}

extension Presence {
    var title: String { (record?.personName ?? newOwner?.name).map { "\($0)’s iPhone" } ?? "Who’s home" }

    /// Nil while it is off.
    var status: String? {
        guard record != nil || newOwner != nil else { return nil }
        if needsYou { return "Needs location" }
        return switch record?.told?.isHome {
        case true?: "Home"
        case false?: "Out"
        case nil: "Turning on"
        }
    }

    /// Whether it is wanted, and iOS doesn't allow it yet.
    var needsYou: Bool { need != nil && (record != nil || newOwner != nil) }

    var isWorking: Bool { record?.told != nil && need == nil && problem == nil }
}
