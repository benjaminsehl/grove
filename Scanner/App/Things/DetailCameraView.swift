import SwiftUI

/// Takes the photos a thing needs, one after another.
struct DetailCameraView: View {
    let room: RoomFile
    let thingID: Thing.ID
    @State private var shot: Shot
    @State private var camera = DetailCamera()
    @State private var range: ClosedRange<Double>?
    @State private var zoom = 1.0
    @State private var isLit = false
    @State private var isBusy = false
    @State private var taken = 0
    @State private var problem: String?
    @Environment(\.dismiss) private var dismiss

    init(room: RoomFile, thingID: Thing.ID, shot: Shot) {
        self.room = room
        self.thingID = thingID
        _shot = State(initialValue: shot)
    }

    var body: some View {
        VStack(spacing: 16) {
            heading
            ZStack {
                CameraPreview(session: camera.session) { point in Task { await camera.focus(at: point) } }
                CameraGrid()
                if let problem { ContentUnavailableView("No picture", systemImage: "camera", description: Text(problem)) }
            }
            .aspectRatio(3 / 4, contentMode: .fit)
            .clipShape(.rect(cornerRadius: 20))
            .overlay(alignment: .bottom) { zoomButtons.padding(12) }
            shots
            controls
        }
        .padding(.vertical)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.backdrop)
        // The camera wants a dark screen around it.
        .environment(\.colorScheme, .dark)
        .task { await start() }
        .onDisappear { Task { await camera.stop() } }
        .sensoryFeedback(.impact, trigger: taken)
    }

    private var heading: some View {
        VStack(spacing: 4) {
            Text(shot.name).font(.title2.weight(.semibold))
            Text(shot.hint).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(minHeight: 72, alignment: .top)
        .padding(.horizontal)
    }

    private var zoomButtons: some View {
        HStack(spacing: 6) {
            ForEach([0.5, 1, 2, 5].filter { range?.contains($0) == true }, id: \.self) { step in
                Button(step.formatted() + "×") {
                    zoom = step
                    Task { await camera.zoom(to: step) }
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(zoom == step ? .ember : .white)
                .frame(width: 44, height: 44)
                .background(.black.opacity(0.5), in: .circle)
            }
        }
        .buttonStyle(.plain)
    }

    /// The shots this thing needs, ticked once taken.
    private var shots: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach((room.thing(thingID)?.wanted ?? []) + [.extra], id: \.name) { choice($0) }
            }
            .padding(.horizontal)
        }
        .scrollIndicators(.hidden)
    }

    private func choice(_ item: Shot) -> some View {
        Button { shot = item } label: {
            HStack(spacing: 4) {
                if isTaken(item) { Image(systemName: "checkmark").foregroundStyle(.ember) }
                Text(item.name)
            }
            .font(.footnote.weight(.semibold))
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(item == shot ? AnyShapeStyle(.glow.opacity(0.25)) : AnyShapeStyle(.card), in: .capsule)
        }
        .buttonStyle(.plain)
    }

    private var controls: some View {
        HStack {
            Button("Light", systemImage: isLit ? "flashlight.on.fill" : "flashlight.off.fill") {
                isLit.toggle()
                Task { await camera.turnLight(on: isLit) }
            }
            .labelStyle(.iconOnly)
            .frame(width: 88, height: 56)
            Spacer()
            Button { Task { await takePhoto() } } label: {
                Circle().fill(isBusy ? .secondary : .primary).frame(width: 66, height: 66)
                    .padding(5)
                    .overlay { Circle().strokeBorder(.primary, lineWidth: 3) }
            }
            .buttonStyle(.plain)
            .disabled(isBusy || range == nil)
            .accessibilityLabel("Take photo")
            Spacer()
            Button("Done") { dismiss() }.fontWeight(.semibold).frame(width: 88, height: 56)
        }
        .tint(.primary)
        .padding(.horizontal)
    }

    private func isTaken(_ shot: Shot) -> Bool {
        room.thing(thingID)?.photos.contains { $0.shot == shot.name } == true
    }

    private func start() async {
        guard await CameraAccess.isAllowed() else {
            problem = CameraAccess.refusal
            return
        }
        range = await camera.start()
        if range == nil { problem = "This device has no back camera." }
    }

    private func takePhoto() async {
        isBusy = true
        defer { isBusy = false }
        do {
            let photo = try await camera.takePhoto()
            await room.add(photo, to: thingID, shot: shot, from: .camera)
            taken += 1
            if shot != .extra { shot = room.thing(thingID)?.missing.first ?? .extra }
            problem = room.problem
        } catch {
            problem = "That photo didn’t work. Try again."
        }
    }
}
