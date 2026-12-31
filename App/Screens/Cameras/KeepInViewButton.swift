import SwiftUI

struct KeepInViewButton: View {
    @AppStorage(KeepInView.key) private var isOn = false

    var body: some View {
        Toggle("Keep people in view", systemImage: "person.fill.viewfinder", isOn: $isOn)
    }
}
