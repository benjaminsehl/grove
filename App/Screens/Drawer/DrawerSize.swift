import SwiftUI

/// The sizes that the drawer's parts share.
@MainActor
enum DrawerSize {
    static let row: CGFloat = 64
    static let gap: CGFloat = 10
    static let margin: CGFloat = 14
    static let handle: CGFloat = 28
    static let scene: CGFloat = 86
    /// The handle and the first scenes, with nothing else.
    static let closed = handle + scene + margin
}
