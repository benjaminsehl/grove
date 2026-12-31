import SwiftUI

/// The system's share sheet, which says whether the file was sent.
struct ShareSheet: UIViewControllerRepresentable {
    let file: URL
    let onFinish: (Bool) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let sheet = UIActivityViewController(activityItems: [file], applicationActivities: nil)
        sheet.completionWithItemsHandler = { _, wasSent, _, _ in onFinish(wasSent) }
        return sheet
    }

    func updateUIViewController(_ sheet: UIActivityViewController, context: Context) {}
}
