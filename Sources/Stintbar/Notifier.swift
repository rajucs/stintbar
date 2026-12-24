import AppKit
import UserNotifications

/// Local notifications. Needs a real .app bundle (see scripts/build-app.sh).
@MainActor
final class Notifier: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    @Published private(set) var denied = false
    private let center: UNUserNotificationCenter?

    override init() {
        center = Bundle.main.bundleIdentifier == nil ? nil : .current()
        super.init()
        center?.delegate = self
        center?.requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
            Task { @MainActor in self?.denied = !granted }
        }
    }

    /// Notices that notifications were switched on in System Settings.
    func refresh() {
        center?.getNotificationSettings { [weak self] settings in
            let denied = settings.authorizationStatus == .denied
            Task { @MainActor in
                if self?.denied != denied { self?.denied = denied }
            }
        }
    }

    /// Opens System Settings at Stintbar's notification page.
    func openSettings() {
        let id = Bundle.main.bundleIdentifier ?? ""
        let pane = "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(id)"
        if let url = URL(string: pane) { NSWorkspace.shared.open(url) }
    }

    func send(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        center?.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }

    /// Show the banner even while the popover is open.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
