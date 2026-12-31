import SwiftUI

struct FloorCanvas: UIViewRepresentable {
    let kit: FloorStageKit
    let sheets: [FloorSheet]
    let isMoving: Bool

    func makeUIView(context: Context) -> FloorCanvasView { FloorCanvasView(kit: kit) }
    func updateUIView(_ view: FloorCanvasView, context: Context) { view.show(sheets, isMoving: isMoving) }
}
