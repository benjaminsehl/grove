import Foundation

extension Camera {
    /// What to know about its picture, or nil when the picture is new.
    func status(of picture: CameraPicture?, at now: Date) -> String? {
        if let picture {
            return picture.time.isJustNow(at: now) ? nil : "Last picture \(picture.time.moment(at: now))"
        }
        return isReachable ? "No picture yet" : "Offline"
    }
}
