import UserNotifications

/// Local notification permission helper for Journal.
enum NotificationPermissionService {
    static func requestAuthorization() async throws -> Bool {
        try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
    }
}
