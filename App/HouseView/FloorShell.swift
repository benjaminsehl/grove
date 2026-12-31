import SwiftUI

/// Another picture of a floor, only to look at, such as the ground around the floor below or the closed floor under
/// another one.
struct FloorShell: View {
    let match: FloorScenes.Match
    var car: Car?
    var isInView = true

    var body: some View {
        FloorPhoto(scene: match.scene, rooms: match.rooms, car: car, showsNames: false, isInView: isInView)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
