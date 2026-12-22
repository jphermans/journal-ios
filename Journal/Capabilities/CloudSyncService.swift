import Foundation

enum CloudSyncServiceError: LocalizedError {
    case accountUnavailable(String)
    case payloadTooLarge
    case invalidCloudData
    case cloudFailure(String)

    var errorDescription: String? {
        switch self {
        case .accountUnavailable(let message):
            return message
        case .payloadTooLarge:
            return "This journal's text is too large for iCloud key-value sync. Your entries remain saved on this device."
        case .invalidCloudData:
            return "Journal found unreadable stored data in iCloud. Your entries on this device were not changed."
        case .cloudFailure(let message):
            return message
        }
    }
}

/// Syncs Journal's compact text payload through iCloud key-value storage.
///
/// Key-value storage is intentionally used only for entry text and metadata.
/// Photos and voice recordings remain in the app's local Documents folder.
@MainActor
final class CloudSyncService {
    static let shared = CloudSyncService()
    static let requiresICloudEntitlement = true

    private static let maximumPayloadSize = 900 * 1_024

    private let ubiquitousStore: NSUbiquitousKeyValueStore

    private init() {
        ubiquitousStore = .default
        _ = ubiquitousStore.synchronize()
    }

    func fetchJournalData(forKey key: String) async throws -> Data? {
        try requireAvailableAccount()
        _ = ubiquitousStore.synchronize()
        return ubiquitousStore.data(forKey: key)
    }

    func saveJournalData(_ data: Data, forKey key: String) async throws {
        guard data.count <= Self.maximumPayloadSize else {
            throw CloudSyncServiceError.payloadTooLarge
        }

        try requireAvailableAccount()

        ubiquitousStore.set(data, forKey: key)
        ubiquitousStore.set(
            Date.now.timeIntervalSince1970,
            forKey: "\(key).cloudRevision"
        )
        _ = ubiquitousStore.synchronize()
    }

    func keyValueData(forKey key: String) -> Data? {
        guard FileManager.default.ubiquityIdentityToken != nil else {
            return nil
        }

        _ = ubiquitousStore.synchronize()
        return ubiquitousStore.data(forKey: key)
    }

    func saveKeyValue(_ value: String, forKey key: String) {
        guard FileManager.default.ubiquityIdentityToken != nil else {
            return
        }

        ubiquitousStore.set(value, forKey: key)
        _ = ubiquitousStore.synchronize()
    }

    func keyValue(forKey key: String) -> String? {
        guard FileManager.default.ubiquityIdentityToken != nil else {
            return nil
        }

        _ = ubiquitousStore.synchronize()
        return ubiquitousStore.string(forKey: key)
    }

    private func requireAvailableAccount() throws {
        guard FileManager.default.ubiquityIdentityToken != nil else {
            throw CloudSyncServiceError.accountUnavailable(
                "Sign in to iCloud in Settings to sync Journal. Your entries remain saved on this device."
            )
        }
    }
}