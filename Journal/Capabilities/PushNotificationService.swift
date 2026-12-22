import UIKit
import UserNotifications

/// Push Notifications registration for Journal.
final class PushNotificationService {
    static let shared = PushNotificationService()

    func requestAuthorization() async throws -> Bool {
        try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
    }

    @MainActor
    func registerForRemoteNotifications() {
        UIApplication.shared.registerForRemoteNotifications()
    }
}
