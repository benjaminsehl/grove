import SwiftUI

/// A speaker's volume, and whether it plays along with the group on show.
struct SpeakerRow: View {
    let speaker: MediaPlayer
    let isPlayingHere: Bool
    let onToggle: () -> Void
    @Environment(HouseStore.self) private var store

    var body: some View {
        let isOffline = speaker.state == .unreachable
        HStack(spacing: 12) {
            Button(action: onToggle) {
                HStack(spacing: 12) {
                    Image(systemName: isPlayingHere ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundStyle(isPlayingHere ? AnyShapeStyle(.ember) : AnyShapeStyle(.secondary))
                    Text(speaker.name).font(.body.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                }
                .frame(width: 150, alignment: .leading)
                .frame(minHeight: 60)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityValue(isPlayingHere ? "In this group" : "Not in this group")
            .sensoryFeedback(.selection, trigger: isPlayingHere)
            if isOffline {
                Text("Offline").font(.footnote).foregroundStyle(.secondary)
                Spacer()
            } else if speaker.volume == nil {
                Spacer()
            } else {
                VolumeSlider(player: speaker)
            }
        }
        .disabled(isOffline)
        .opacity(isOffline ? 0.5 : 1)
    }
}
