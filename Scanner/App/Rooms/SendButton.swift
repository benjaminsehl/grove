import SwiftUI

/// Sends what is new about the room, or all of it again. The share sheet can say a file was sent when it never arrived.
struct SendButton: View {
    let package: RoomPackage
    let details: RoomDetails
    let scans: [Scan.ID]

    @State private var new: [String] = []
    @State private var hasFiles = false
    @State private var parcel: Parcel?
    @State private var isPacking = false
    @State private var problem: String?

    var body: some View {
        VStack(spacing: 8) {
            Button { Task { await pack() } } label: {
                HStack(spacing: 8) {
                    if isPacking { ProgressView().tint(.black) } else { Image(systemName: "paperplane.fill") }
                    Text(isPacking ? "Packing" : isAgain ? "Send again" : "Send \(package.place.room)")
                }
                .font(.body.weight(.semibold))
                .foregroundStyle(new.isEmpty ? AnyShapeStyle(hasFiles ? HierarchicalShapeStyle.primary : .secondary) : AnyShapeStyle(.black))
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(new.isEmpty ? .card : .glow, in: .capsule)
            }
            .buttonStyle(.plain)
            .disabled(!hasFiles || isPacking)
            if let note {
                Text(note).font(.footnote).foregroundStyle(.secondary)
            }
        }
        // Closing the camera or typing a note doesn't make this appear again, so it watches for both.
        .onChange(of: details, initial: true, refresh)
        .onChange(of: scans, refresh)
        .sheet(item: $parcel) { parcel in
            ShareSheet(file: parcel.zip) { wasSent in finish(parcel, wasSent: wasSent) }
                .presentationDetents([.medium, .large])
        }
    }

    private var isAgain: Bool { hasFiles && new.isEmpty }

    private var note: String? {
        problem ?? (new.isEmpty ? nil : "\(new.count) new files. Choose AirDrop, then your Mac.")
    }

    private func refresh() {
        new = package.newFiles()
        hasFiles = !package.files().isEmpty
    }

    private func pack() async {
        isPacking = true
        defer { isPacking = false }
        do {
            refresh()
            RoomPackage.removeOldZips()
            let files = package.files()
            let wanted = Set(new.isEmpty ? Array(files.keys) : new)
            parcel = Parcel(zip: try await package.zip(wanted.sorted()), files: files.filter { wanted.contains($0.key) })
            problem = nil
        } catch {
            problem = "It couldn’t be packed: \(error.localizedDescription)"
        }
    }

    private func finish(_ parcel: Parcel, wasSent: Bool) {
        do {
            // A sent zip stays until the next one, because the app that took it may still be reading it.
            if wasSent {
                try package.markSent(parcel.files)
            } else {
                try FileManager.default.removeItem(at: parcel.zip.deletingLastPathComponent())
            }
        } catch {
            problem = wasSent ? "It was sent, but the phone couldn’t note that: \(error.localizedDescription)" : error.localizedDescription
        }
        self.parcel = nil
        refresh()
    }
}
