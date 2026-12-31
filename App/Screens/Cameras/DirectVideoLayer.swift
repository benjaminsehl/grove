import SwiftUI
import WebRTC

/// Shows direct video without any controls over it.
struct DirectVideoLayer: UIViewRepresentable {
    let video: DirectVideo

    func makeCoordinator() -> DirectVideo { video }

    func makeUIView(context: Context) -> RTCMTLVideoView {
        let view = RTCMTLVideoView()
        view.videoContentMode = .scaleAspectFit
        video.track.add(view)
        return view
    }

    func updateUIView(_ view: RTCMTLVideoView, context: Context) {}

    static func dismantleUIView(_ view: RTCMTLVideoView, coordinator video: DirectVideo) {
        video.track.remove(view)
    }
}
