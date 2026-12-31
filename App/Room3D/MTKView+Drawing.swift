import MetalKit

extension MTKView {
    func keepDrawing() {
        enableSetNeedsDisplay = false
        isPaused = false
    }

    /// Saves the battery while nothing moves.
    func drawOnlyWhenAsked() {
        isPaused = true
        enableSetNeedsDisplay = true
    }
}
