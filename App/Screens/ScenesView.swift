import SwiftUI

/// Every scene in the house, and a switch for each whole floor.
struct ScenesView: View {
    @Environment(HouseStore.self) private var store

    var body: some View {
        ScrollView {
            if let house = store.house {
                VStack(alignment: .leading, spacing: 20) {
                    SceneGrid(scenes: house.scenes + house.rooms.flatMap(\.scenes))
                    Text("A whole floor").font(.headline).foregroundStyle(.secondary)
                    switches(for: house.floors.filter { !$0.reachableLights.isEmpty })
                }
                .padding()
            }
        }
        .background(.backdrop)
        .navigationTitle("Scenes")
    }

    private func switches(for floors: [Floor]) -> some View {
        VStack(spacing: 0) {
            ForEach(floors) { floor in
                FloorSwitch(floor: floor)
                if floor.id != floors.last?.id { Divider() }
            }
        }
        .padding(.horizontal, 16)
        .cardBackground()
    }
}

/// Off and On for every light on a floor.
private struct FloorSwitch: View {
    let floor: Floor
    @Environment(HouseStore.self) private var store
    @State private var taps = 0

    var body: some View {
        HStack(spacing: 8) {
            Text(floor.name).font(.body.weight(.semibold))
            Spacer()
            button("Off", action: store.turnOff)
            button("On", action: store.turnOn)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .tint(.primary)
        .frame(minHeight: 68)
        .sensoryFeedback(.impact, trigger: taps)
    }

    private func button(_ title: String, action: @escaping (Floor) -> Void) -> some View {
        Button(title) {
            taps += 1
            action(floor)
        }
        .accessibilityLabel("\(floor.name) \(title.lowercased())")
    }
}

#Preview {
    NavigationStack { ScenesView() }
        .modifier(DemoPreview())
}
