import AVFoundation
import SwiftUI
import Vision
import VisionKit

/// The camera, looking for a HomeKit code. Shows nothing where it can't be used.
struct CodeScanner: View {
    let onCode: @MainActor (HomeKitCode) -> Void
    @State private var canScan = false

    var body: some View {
        Group {
            if canScan { Viewfinder(onCode: onCode) }
        }
        .task {
            guard DataScannerViewController.isSupported, await AVCaptureDevice.requestAccess(for: .video) else { return }
            canScan = DataScannerViewController.isAvailable
        }
    }
}

private struct Viewfinder: UIViewControllerRepresentable {
    let onCode: @MainActor (HomeKitCode) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr]), .text()], recognizesMultipleItems: true, isHighlightingEnabled: false
        )
        scanner.delegate = context.coordinator
        try? scanner.startScanning()
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.onCode = onCode
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    @MainActor
    final class Coordinator: DataScannerViewControllerDelegate {
        var onCode: @MainActor (HomeKitCode) -> Void = { _ in }

        func dataScanner(_ scanner: DataScannerViewController, didAdd added: [RecognizedItem], allItems: [RecognizedItem]) {
            look(at: added)
        }

        func dataScanner(_ scanner: DataScannerViewController, didUpdate updated: [RecognizedItem], allItems: [RecognizedItem]) {
            look(at: updated)
        }

        private func look(at items: [RecognizedItem]) {
            let code = items.lazy.compactMap { item -> HomeKitCode? in
                switch item {
                case .barcode(let barcode): barcode.payloadStringValue.flatMap(HomeKitCode.init(square:))
                case .text(let text): HomeKitCode(label: text.transcript)
                @unknown default: nil
                }
            }.first
            if let code { onCode(code) }
        }
    }
}
