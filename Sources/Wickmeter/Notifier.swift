import AppKit
import UserNotifications
import WickmeterCore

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

    /// Opens System Settings at Wickmeter's notification page.
    func openSettings() {
        let id = Bundle.main.bundleIdentifier ?? ""
        let pane = "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(id)"
        if let url = URL(string: pane) { NSWorkspace.shared.open(url) }
    }

    /// The default sound belongs to the notification, so a Focus mode silences it.
    /// A named system sound is played by the app itself.
    func send(title: String, body: String, sound: String) {
        guard let center, !denied else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        if sound == Settings.defaultSound { content.sound = .default }
        if sound != Settings.noSound && sound != Settings.defaultSound { play(sound) }
        center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }

    /// The system sounds on this Mac, such as "Glass".
    static let systemSounds: [String] = {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: "/System/Library/Sounds")) ?? []
        return files.map { ($0 as NSString).deletingPathExtension }.filter { !$0.isEmpty }.sorted()
    }()

    func play(_ sound: String) {
        NSSound(named: sound)?.play()
    }

    /// Show the banner even while the popover is open.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
