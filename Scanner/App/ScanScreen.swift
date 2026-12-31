import SwiftUI

/// The camera with the scan's title and buttons over it.
struct ScanScreen<Camera: View>: View {
    let title: String
    let phase: ScanPhase
    let photos: PhotoRecorder
    let finish: () -> Void
    var scanAgain: (() -> Void)?
    var saveAgain: (() -> Void)?
    /// Whether to say how much of the way around the person has been.
    var showsSides = false
    @ViewBuilder let camera: Camera

    @State private var isLit = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        // The black keeps the screen, and its buttons, there while there is no camera picture.
        ZStack {
            Color.black
            camera
        }
        .ignoresSafeArea()
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 14) {
                Text(title).font(.title2.weight(.semibold))
                Text(message).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                if phase == .scanning, let warning {
                    Label(warning, systemImage: "exclamationmark.triangle.fill").font(.callout.weight(.semibold)).foregroundStyle(.ember)
                }
                buttons
            }
            .padding(20)
            .frame(maxWidth: .infinity)
            .glassEffect(.regular, in: .rect(cornerRadius: 32))
            .padding(12)
        }
        // Words over the camera are always light.
        .environment(\.colorScheme, .dark)
        // The screen turning off would end the scan.
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .onChange(of: phase) {
            if phase != .scanning, isLit { isLit = CameraLight.turn(on: false) }
        }
    }

    private var message: String {
        switch phase {
        case .preparing: "Starting the camera. Point the phone at a wall, a step or two away."
        case .scanning: progress
        case .saving: "Saving. Keep the app open."
        case .saved: "Saved, with \(photos.count) photos."
        case .failed(let problem): problem
        }
    }

    private var progress: String {
        var parts = ["\(photos.count) photos"]
        if let megapixels = photos.megapixels { parts.append("\(megapixels) MP") }
        if showsSides { parts.append("\(photos.sides.covered) of \(SideCoverage.sides) sides") }
        return parts.joined(separator: " · ")
    }

    private var warning: String? {
        if photos.isLost {
            "The phone has lost its place, so photos have stopped. Add light, and point it back at something it just saw."
        } else if photos.isRushed {
            "Slow down for sharp photos."
        } else if photos.depth.isPoor {
            "The depth sensor can’t see well. Wipe the back of the phone, then move closer to the wall."
        } else {
            nil
        }
    }

    private var buttons: some View {
        phaseButtons
            .controlSize(.large)
            .buttonBorderShape(.capsule)
    }

    @ViewBuilder private var phaseButtons: some View {
        switch phase {
        case .preparing:
            Button("Cancel") { dismiss() }
        case .scanning:
            HStack(spacing: 20) {
                Button("Light", systemImage: isLit ? "flashlight.on.fill" : "flashlight.off.fill") {
                    isLit = CameraLight.turn(on: !isLit)
                }
                Button("Close-up", systemImage: "camera.macro") { photos.takeCloseUp() }
                Button("Finish", action: finish).buttonStyle(.borderedProminent).foregroundStyle(.black)
            }
            .labelStyle(.iconOnly)
        case .saving:
            ProgressView()
        case .saved:
            Button("Done") { dismiss() }.buttonStyle(.borderedProminent).foregroundStyle(.black)
        case .failed:
            HStack {
                if let saveAgain {
                    Button("Save again", action: saveAgain)
                } else if let scanAgain {
                    Button("Scan again", action: scanAgain)
                }
                Button("Done") { dismiss() }.buttonStyle(.borderedProminent).foregroundStyle(.black)
            }
        }
    }
}
