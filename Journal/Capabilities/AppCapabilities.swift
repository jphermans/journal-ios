import Foundation

/// Apple capabilities supported by Journal's configured target.
enum AppCapability: String, CaseIterable, Identifiable, Codable {
    case iCloud
    case pushNotifications
    case appGroups
    case signInWithApple
    case healthKit
    case associatedDomains
    case inAppPurchase
    case widgets
    case liveActivities
    case camera
    case photoLibrary
    case location
    case notifications
    case faceID

    var id: String { rawValue }

    var title: String {
        switch self {
        case .iCloud: return "iCloud"
        case .pushNotifications: return "Push Notifications"
        case .appGroups: return "App Groups"
        case .signInWithApple: return "Sign in with Apple"
        case .healthKit: return "HealthKit"
        case .associatedDomains: return "Associated Domains"
        case .inAppPurchase: return "In-App Purchase / StoreKit"
        case .widgets: return "Home & Lock Screen Widgets"
        case .liveActivities: return "Live Activities"
        case .camera: return "Camera"
        case .photoLibrary: return "Photo Library"
        case .location: return "Location Services"
        case .notifications: return "Notifications"
        case .faceID: return "Face ID / Biometrics"
        }
    }
}

enum AppCapabilityConfiguration {
    static let enabled: [AppCapability] = [
        .iCloud,
        .pushNotifications,
        .camera,
        .photoLibrary,
        .notifications
    ]

    static let appBundleIdentifier = "io.jphsystems.Journal"
    static let appGroupIdentifier: String? = nil
    static let associatedDomain: String? = nil
    static let iCloudContainerIdentifiers: [String] = []
    static let usesICloud = true
}