import SwiftUI

/// Covers the app with the counter view when an iPad is plugged in and left alone, and keeps the screen on.
struct CounterMode: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var widthClass
    @State private var timer = RestTimer()
    @State private var isPluggedIn = false

    func body(content: Content) -> some View {
        content
            .environment(timer)
            .accessibilityHidden(timer.isResting)
            .background(TouchWatcher { timer.touched() })
            .overlay {
                ZStack {
                    if timer.isResting { CounterView { timer.wake() } }
                }
                .animation(.smooth, value: timer.isResting)
            }
            .statusBarHidden(timer.isResting)
            .persistentSystemOverlays(timer.isResting ? .hidden : .automatic)
            .onAppear {
                UIDevice.current.isBatteryMonitoringEnabled = true
                readBattery()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryStateDidChangeNotification)) { _ in
                readBattery()
            }
            // The keyboard has its own window, so its touches don't reach the watcher.
            .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidChangeNotification)) { _ in
                timer.touched()
            }
            .onChange(of: isReady, initial: true) { timer.setReady(isReady) }
            .onChange(of: timer.isResting) { restingChanged() }
    }

    /// iPhones are always narrow here, because the app doesn't turn sideways on them.
    private var isReady: Bool {
        isPluggedIn && widthClass == .regular && scenePhase != .background
    }

    /// Keeps the screen on for the counter view, and puts away a keyboard that would cover it.
    private func restingChanged() {
        UIApplication.shared.isIdleTimerDisabled = timer.isResting
        if timer.isResting {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        }
    }

    /// The simulator has no battery, and counts as plugged in.
    private func readBattery() {
        isPluggedIn = UIDevice.current.batteryState != .unplugged
    }
}
