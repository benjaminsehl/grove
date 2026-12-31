import Metal
import SwiftUI

extension MTLClearColor {
    init(_ color: Color.Resolved) {
        self.init(red: Double(color.red), green: Double(color.green), blue: Double(color.blue), alpha: Double(color.opacity))
    }
}
