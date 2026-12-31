import UIKit
import UserNotifications

/// Lets the house alert this iPhone, such as when the dryer is done. Home Assistant sends them to the phone that
/// `Presence` signed up, so an iPhone that is nobody's gets none.
final class Alerts: NSObject, UIApplicationDelegate {
    private struct SignUp {
        let record: PhoneRecord
        let server: Server
        let address: URL
    }

    /// Waits for Apple's token.
    private var signUp: SignUp?
    /// The registration that the house has the current token for. It hears it again after each launch, because tokens change.
    private var toldWebhook: String?
    private var isAsking = false

    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    /// Asks for permission the first time, and only once the house can send alerts. What fails is tried again when the
    /// app comes back on screen.
    func turnOn(for record: PhoneRecord, at server: Server) async {
        #if !DEBUG // Apple takes alerts for a build from Xcode elsewhere, so its token would only break them.
        guard !isAsking, toldWebhook != record.webhook else { return }
        isAsking = true
        defer { isAsking = false }
        guard let address = try? await PhoneTracker(server: server).alertAddress(),
              (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) == true
        else { return }
        signUp = SignUp(record: record, server: server, address: address)
        UIApplication.shared.registerForRemoteNotifications()
        #endif
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken token: Data) {
        guard let signUp else { return }
        self.signUp = nil
        Task {
            let tracker = PhoneTracker(server: signUp.server)
            // If it fails, the next time the app comes on screen tries again.
            guard (try? await tracker.takeAlerts(on: .current, of: signUp.record, token: token, through: signUp.address)) != nil
            else { return }
            toldWebhook = signUp.record.webhook
        }
    }
}

extension Alerts: UNUserNotificationCenterDelegate {
    /// Shows them while the app is open too.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
