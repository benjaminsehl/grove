import PhotosUI
import SwiftUI

/// One shot a thing needs: its photos, or a place to add one.
struct ShotTile: View {
    let room: RoomFile
    let thing: Thing
    let shot: Shot
    let takePhoto: () -> Void

    @State private var isChoosing = false
    @State private var chosen: [PhotosPickerItem] = []
    @State private var isAdding = false

    private var photos: [DetailPhoto] { thing.photos.filter { $0.shot == shot.name } }

    var body: some View {
        Menu {
            Button("Take a photo", systemImage: "camera", action: takePhoto)
            Button("Choose from Photos", systemImage: "photo.on.rectangle") { isChoosing = true }
            if photos.isEmpty, shot != .extra {
                Button("Not needed", systemImage: "minus.circle") { room.change(thing.id) { $0.skipped.insert(shot.name) } }
            }
            if let last = photos.last {
                Button("Delete the last photo", systemImage: "trash", role: .destructive) { room.delete(last, from: thing.id) }
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                picture
                Text(shot.name).font(.footnote.weight(.semibold)).lineLimit(1)
            }
        } primaryAction: {
            takePhoto()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(shot.name)
        .accessibilityValue(photos.isEmpty ? "Missing" : photos.count == 1 ? "1 photo" : "\(photos.count) photos")
        .photosPicker(isPresented: $isChoosing, selection: $chosen, matching: .images)
        .onChange(of: chosen) { if !chosen.isEmpty { isAdding = true } }
        .task(id: chosen) { await addChosen() }
    }

    private var picture: some View {
        Color.card
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let last = photos.last {
                    PhotoThumbnail(file: room.url(of: last))
                } else {
                    Image(systemName: isShownByWalk ? "checkmark" : "camera")
                        .font(.title2)
                        .foregroundStyle(isShownByWalk ? .ember : .secondary)
                }
                if isAdding { ProgressView() }
            }
            .clipShape(.rect(cornerRadius: 16))
            .overlay {
                if photos.isEmpty, !isShownByWalk {
                    RoundedRectangle(cornerRadius: 16).strokeBorder(.wall, style: StrokeStyle(lineWidth: 1, dash: [5]))
                }
            }
            .overlay(alignment: .topTrailing) {
                if photos.count > 1 {
                    Text(photos.count, format: .number)
                        .font(.caption.weight(.semibold))
                        .padding(6)
                        .foregroundStyle(.white)
                        .background(.black.opacity(0.6), in: .circle)
                        .padding(6)
                }
            }
    }

    /// Walking around the thing already showed this side.
    private var isShownByWalk: Bool {
        photos.isEmpty && shot != .extra && !thing.missing.contains(shot)
    }

    private func addChosen() async {
        for item in chosen {
            do {
                guard let data = try await item.loadTransferable(type: Data.self) else { continue }
                await room.add(data, to: thing.id, shot: shot, from: .library)
            } catch {
                room.problem = "A photo from your library didn’t load: \(error.localizedDescription)"
            }
        }
        chosen = []
        isAdding = false
    }
}
