import MetalKit
import SwiftUI

/// Shows the zoom over everything on the first screen.
struct HouseZoomView: UIViewRepresentable {
    let renderer: HouseReliefRenderer

    func makeUIView(context: Context) -> MTKView { renderer.makeView() }
    func updateUIView(_ view: MTKView, context: Context) {}
}
