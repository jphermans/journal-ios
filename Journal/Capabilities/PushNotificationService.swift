import UIKit
import UserNotifications

/// Push Notifications registration for Journal.
@MainActor
final class PushNotificationService {
    static let shared = PushNotificationService()

    private init() {}

    func requestAuthorization() async throws -> Bool {
        try await UNUserNotificationCenter.current().requestAuthorization(
            options: [.alert, .badge, .sound]
        )
    }

    func registerForRemoteNotifications() {
        UIApplication.shared.registerForRemoteNotifications()
    }
}