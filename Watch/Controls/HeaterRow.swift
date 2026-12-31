import SwiftUI

/// How warm it is at a heater. It opens the temperature to turn.
struct HeaterRow: View {
    let heater: Climate

    var body: some View {
        NavigationLink(value: WatchPage.heater(heater.id)) {
            HStack {
                VStack(alignment: .leading, spacing: 0) {
                    Text(heater.name).font(.body.weight(.semibold))
                    Text("\(heater.kind.name), \(heater.status.lowercased())")
                        .font(.footnote)
                        .foregroundStyle(heater.activity == .heating ? AnyShapeStyle(.glow) : AnyShapeStyle(.secondary))
                }
                Spacer()
                if let current = heater.current { Text(current.degrees).font(.title3.weight(.semibold)) }
            }
        }
        .disabled(heater.setting == nil)
    }
}
