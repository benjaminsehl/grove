import SwiftUI

/// One room: a tap adds it as loud as it is now, and another takes it out. It says what the room has on already.
struct RoomChoice: View {
    let speaker: MediaPlayer
    @Binding var volume: Double?

    var body: some View {
        HStack(spacing: 12) {
            Button {
                volume = volume == nil ? speaker.startingVolume : nil
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: volume == nil ? "circle" : "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(volume == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.ember))
                    name
                    Spacer(minLength: 0)
                }
                // The slider takes the rest of a chosen row. Otherwise all of the row can be tapped.
                .frame(maxWidth: volume == nil ? .infinity : 150)
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(volume == nil ? [] : .isSelected)
            if let level = volume {
                LevelSlider(name: "\(speaker.name) volume", level: level) { volume = $0 }
            }
        }
        .sensoryFeedback(.selection, trigger: volume == nil)
    }

    private var name: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(speaker.name).font(.body.weight(.semibold)).minimumScaleFactor(0.8)
            if speaker.state == .playing, let title = speaker.title {
                Text(title).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
    }
}
