import Foundation
import Observation
import UIKit
import UserNotifications
import EventKit

enum ServiceStatus: Equatable {
    case idle
    case working
    case success(String)
    case failure(String)
}

enum NotificationPermission: Equatable {
    case unknown
    case authorized
    case denied
}

@MainActor
@Observable
final class JournalStore {
    enum SyncState: Equatable {
        case localOnly
        case synced(Date)
        case iCloudUnavailable(String)
        case failed(String)
    }

    var entries: [JournalEntry] = []
    var filter: TimelineFilter = .all
    var searchText = ""
    var syncState: SyncState = .localOnly
    var dailyReminderEnabled = false
    var reminderTime = JournalStore.defaultReminderTime
    var notificationPermission: NotificationPermission = .unknown
    var dailyReminderStatus: ServiceStatus = .idle
    var prompt = JournalPrompt.prompt(for: .now)
    var settings = JournalSettings()

    @ObservationIgnored private let eventStore = EKEventStore()
    @ObservationIgnored private let cloud = CloudSyncService.shared
    @ObservationIgnored private let reminderIdentifier = "journal.daily.prompt"
    @ObservationIgnored private let categoryIdentifier = "journal.prompt"
    @ObservationIgnored private let cloudKey = "journal.entries.v1"
    @ObservationIgnored private let settingsCloudKey = "journal.settings.v1"
    @ObservationIgnored private var localRevision = Date.distantPast
    @ObservationIgnored private var scheduledSync: Task<Void, Never>?

    private enum DefaultsKey {
        static let dailyReminderEnabled = "journal.dailyReminderEnabled"
        static let reminderTime = "journal.reminderTime"
        static let localRevision = "journal.localRevision"
        static let journalSettings = "journal.settings"
    }

    // MARK: - Derived state

    var filteredEntries: [JournalEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let cutoff = Date.now.addingTimeInterval(-7 * 24 * 60 * 60)
        return entries
            .filter { entry in
                switch filter {
                case .all:
                    return true
                case .recent:
                    return entry.createdAt >= cutoff
                case .mood(let mood):
                    return entry.mood == mood
                }
            }
            .filter { entry in
                guard !query.isEmpty else { return true }
                return entry.displayTitle.lowercased().contains(query)
                    || entry.body.lowercased().contains(query)
                    || entry.transcript.lowercased().contains(query)
                    || entry.mood.label.lowercased().contains(query)
            }
            .sorted { $0.createdAt > $1.createdAt }
    }

    var groupedEntries: [DayGroup] {
        let calendar = Calendar.current
        var order: [Date] = []
        var buckets: [Date: [JournalEntry]] = [:]
        for entry in filteredEntries {
            let day = calendar.startOfDay(for: entry.createdAt)
            if buckets[day] == nil { order.append(day) }
            buckets[day, default: []].append(entry)
        }
        return order.map { DayGroup(day: $0, entries: buckets[$0] ?? []) }
    }

    var totalWords: Int {
        entries.reduce(0) { $0 + $1.wordCount }
    }

    var syncSummary: String {
        switch syncState {
        case .localOnly:
            return "Saved on this device"
        case .synced(let date):
            return "Synced \(date.formatted(date: .omitted, time: .shortened))"
        case .iCloudUnavailable(let message):
            return message
        case .failed(let message):
            return message
        }
    }

    // MARK: - Lifecycle

    func start() async {
        MediaStore.prepareDirectories()
        let hadLocalEntries = loadEntries()
        loadPreferences()
        loadJournalSettings()
        refreshPrompt()
        await refreshFromCloud()
        filter = settings.startingTimeline.timelineFilter

        if hadLocalEntries || !entries.isEmpty {
            removeOrphanedMedia()
        }

        await refreshNotificationPermission()
        if dailyReminderEnabled {
            await scheduleDailyReminder()
        }
    }

    func refreshPrompt() {
        prompt = JournalPrompt.prompt(for: .now)
    }

    // MARK: - Entries

    private var entriesURL: URL {
        MediaStore.documents.appendingPathComponent("entries.json")
    }

    private func loadEntries() -> Bool {
        do {
            let data = try Data(contentsOf: entriesURL)
            entries = try JSONDecoder().decode([JournalEntry].self, from: data)

            if let storedRevision = UserDefaults.standard.object(
                forKey: DefaultsKey.localRevision
            ) as? Date {
                localRevision = storedRevision
            } else {
                localRevision = entries.map(\.updatedAt).max() ?? .distantPast
            }
            return true
        } catch {
            entries = []
            localRevision = .distantPast
            return false
        }
    }

    @discardableResult
    private func saveEntriesLocally() -> Bool {
        do {
            let data = try JSONEncoder().encode(entries)
            try data.write(to: entriesURL, options: .atomic)
            return true
        } catch {
            syncState = .failed("Could not save to this device.")
            return false
        }
    }

    func upsert(_ entry: JournalEntry) {
        var updated = entry
        updated.title = entry.title.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.body = entry.body.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.updatedAt = .now

        if let index = entries.firstIndex(where: { $0.id == updated.id }) {
            let previous = entries[index]
            previous.photoFiles
                .filter { !updated.photoFiles.contains($0) }
                .forEach(MediaStore.deletePhoto(named:))
            if let oldVoice = previous.voiceFile, oldVoice != updated.voiceFile {
                MediaStore.deleteAudio(named: oldVoice)
            }
            entries[index] = updated
        } else {
            entries.append(updated)
        }

        persist()
    }

    func delete(_ id: UUID) {
        guard let entry = entries.first(where: { $0.id == id }) else { return }

        entry.photoFiles.forEach(MediaStore.deletePhoto(named:))
        if let voice = entry.voiceFile {
            MediaStore.deleteAudio(named: voice)
        }

        entries.removeAll { $0.id == id }
        persist()
    }

    private func persist() {
        localRevision = .now
        saveLocalRevision()

        guard saveEntriesLocally() else { return }
        scheduleCloudPush()
    }

    private func saveLocalRevision() {
        UserDefaults.standard.set(localRevision, forKey: DefaultsKey.localRevision)
    }

    private func removeOrphanedMedia() {
        let referencedPhotos = Set(entries.flatMap(\.photoFiles))
        let referencedAudio = Set(entries.compactMap(\.voiceFile))
        let manager = FileManager.default

        if let names = try? manager.contentsOfDirectory(atPath: MediaStore.photosDirectory.path) {
            for name in names where !referencedPhotos.contains(name) {
                MediaStore.deletePhoto(named: name)
            }
        }

        if let names = try? manager.contentsOfDirectory(atPath: MediaStore.audioDirectory.path) {
            for name in names where !referencedAudio.contains(name) {
                MediaStore.deleteAudio(named: name)
            }
        }
    }

    // MARK: - iCloud sync

    private struct CloudPayload: Codable {
        var entries: [JournalEntry]
        var updatedAt: Date
    }

    private func scheduleCloudPush() {
        scheduledSync?.cancel()
        scheduledSync = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled, let self else { return }
            await self.pushToCloud()
        }
    }

    private func pushToCloud() async {
        let revision = localRevision == .distantPast ? Date.now : localRevision
        let payload = CloudPayload(
            entries: entries.map(cloudSafeEntry),
            updatedAt: revision
        )

        do {
            let encoder = PropertyListEncoder()
            encoder.outputFormat = .binary
            let data = try encoder.encode(payload)
            try await cloud.saveJournalData(data, forKey: cloudKey)
            syncState = .synced(.now)
        } catch let error as CloudSyncServiceError {
            applyCloudError(error)
        } catch {
            syncState = .failed(
                "iCloud could not sync right now. Your entries remain saved on this device."
            )
        }
    }

    func refreshFromCloud() async {
        scheduledSync?.cancel()
        scheduledSync = nil
        refreshSettingsFromCloud()

        do {
            guard let data = try await cloud.fetchJournalData(forKey: cloudKey) else {
                if entries.isEmpty {
                    syncState = .localOnly
                } else {
                    await pushToCloud()
                }
                return
            }

            guard let payload = decodeCloudPayload(data) else {
                syncState = .failed(
                    "Journal found unreadable data in iCloud. Your entries on this device were not changed."
                )
                return
            }

            if payload.updatedAt > localRevision {
                entries = entriesPreservingLocalMedia(from: payload.entries)
                guard saveEntriesLocally() else { return }
                localRevision = payload.updatedAt
                saveLocalRevision()
                removeOrphanedMedia()
                syncState = .synced(.now)
            } else if localRevision > payload.updatedAt {
                await pushToCloud()
            } else {
                syncState = .synced(.now)
            }
        } catch let error as CloudSyncServiceError {
            applyCloudError(error)
        } catch {
            syncState = .failed(
                "iCloud could not sync right now. Your entries remain saved on this device."
            )
        }
    }

    private func decodeCloudPayload(_ data: Data) -> CloudPayload? {
        if let payload = try? PropertyListDecoder().decode(
            CloudPayload.self,
            from: data
        ) {
            return payload
        }

        return try? JSONDecoder().decode(CloudPayload.self, from: data)
    }

    private func cloudSafeEntry(_ entry: JournalEntry) -> JournalEntry {
        var cloudEntry = entry
        cloudEntry.photoFiles = []
        cloudEntry.voiceFile = nil
        return cloudEntry
    }

    private func entriesPreservingLocalMedia(
        from cloudEntries: [JournalEntry]
    ) -> [JournalEntry] {
        let localEntries = Dictionary(
            uniqueKeysWithValues: entries.map { ($0.id, $0) }
        )

        return cloudEntries.map { cloudEntry in
            var merged = cloudEntry
            let localEntry = localEntries[cloudEntry.id]

            let photoCandidates = localEntry?.photoFiles ?? cloudEntry.photoFiles
            merged.photoFiles = photoCandidates.filter {
                mediaFileExists(named: $0, in: MediaStore.photosDirectory)
            }

            let voiceCandidate = localEntry?.voiceFile ?? cloudEntry.voiceFile
            if let voiceCandidate,
               mediaFileExists(
                named: voiceCandidate,
                in: MediaStore.audioDirectory
               ) {
                merged.voiceFile = voiceCandidate
            } else {
                merged.voiceFile = nil
            }

            return merged
        }
    }

    private func mediaFileExists(named name: String, in directory: URL) -> Bool {
        guard isSafeMediaName(name) else { return false }

        return FileManager.default.fileExists(
            atPath: directory.appendingPathComponent(name).path
        )
    }

    private func isSafeMediaName(_ name: String) -> Bool {
        guard !name.isEmpty, name != ".", name != ".." else { return false }
        return (name as NSString).lastPathComponent == name
    }

    private func applyCloudError(_ error: CloudSyncServiceError) {
        switch error {
        case .accountUnavailable(let message):
            syncState = .iCloudUnavailable(message)
        case .payloadTooLarge, .invalidCloudData, .cloudFailure:
            syncState = .failed(
                error.errorDescription
                    ?? "iCloud could not sync right now. Your entries remain saved on this device."
            )
        }
    }

    // MARK: - Journal settings

    func setShowsWritingPrompt(_ value: Bool) {
        updateSettings {
            $0.showsWritingPrompt = value
        }
    }

    func setShowsEntryCounts(_ value: Bool) {
        updateSettings {
            $0.showsEntryCounts = value
        }
    }

    func setStartingTimeline(_ value: StartingTimeline) {
        updateSettings {
            $0.startingTimeline = value
        }
    }

    func setCalendarAccess(_ value: CalendarAccessPreference) {
        updateSettings {
            $0.calendarAccess = value
        }
    }

    private func updateSettings(_ update: (inout JournalSettings) -> Void) {
        var updated = settings
        update(&updated)
        updated.updatedAt = .now
        settings = updated
        saveJournalSettingsLocally()
        saveSettingsToCloud()
    }

    private func loadJournalSettings() {
        guard let data = UserDefaults.standard.data(
            forKey: DefaultsKey.journalSettings
        ),
        let decoded = try? JSONDecoder().decode(
            JournalSettings.self,
            from: data
        ) else {
            settings = JournalSettings()
            return
        }

        settings = decoded
    }

    private func saveJournalSettingsLocally() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: DefaultsKey.journalSettings)
    }

    private func refreshSettingsFromCloud() {
        guard let encoded = cloud.keyValue(forKey: settingsCloudKey),
              let data = Data(base64Encoded: encoded),
              let cloudSettings = try? JSONDecoder().decode(
                JournalSettings.self,
                from: data
              ) else {
            if settings.updatedAt > .distantPast {
                saveSettingsToCloud()
            }
            return
        }

        if cloudSettings.updatedAt > settings.updatedAt {
            settings = cloudSettings
            saveJournalSettingsLocally()
        } else if settings.updatedAt > cloudSettings.updatedAt {
            saveSettingsToCloud()
        }
    }

    private func saveSettingsToCloud() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        cloud.saveKeyValue(data.base64EncodedString(), forKey: settingsCloudKey)
    }

    // MARK: - Preferences

    static var defaultReminderTime: Date {
        Calendar.current.date(bySettingHour: 21, minute: 0, second: 0, of: .now) ?? .now
    }

    private func loadPreferences() {
        let defaults = UserDefaults.standard
        dailyReminderEnabled = defaults.bool(forKey: DefaultsKey.dailyReminderEnabled)
        if let stored = defaults.object(forKey: DefaultsKey.reminderTime) as? Date {
            reminderTime = stored
        }
    }

    private func savePreferences() {
        let defaults = UserDefaults.standard
        defaults.set(dailyReminderEnabled, forKey: DefaultsKey.dailyReminderEnabled)
        defaults.set(reminderTime, forKey: DefaultsKey.reminderTime)
    }

    // MARK: - Notifications and daily prompt

    private func registerNotificationCategory() {
        let open = UNNotificationAction(
            identifier: "journal.open",
            title: "Open journal",
            options: [.foreground]
        )
        let category = UNNotificationCategory(
            identifier: categoryIdentifier,
            actions: [open],
            intentIdentifiers: []
        )
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }

    func refreshNotificationPermission() async {
        let notificationSettings = await UNUserNotificationCenter.current()
            .notificationSettings()
        notificationPermission = JournalStore.permission(
            from: notificationSettings.authorizationStatus
        )

        if notificationPermission == .authorized {
            PushNotificationService.shared.registerForRemoteNotifications()
        }
    }

    private static func permission(from status: UNAuthorizationStatus) -> NotificationPermission {
        switch status {
        case .authorized, .provisional, .ephemeral:
            return .authorized
        case .denied:
            return .denied
        case .notDetermined:
            return .unknown
        @unknown default:
            return .unknown
        }
    }

    private func requestNotificationAuthorization() async -> Bool {
        registerNotificationCategory()

        do {
            let granted = try await PushNotificationService.shared.requestAuthorization()
            notificationPermission = granted ? .authorized : .denied
            if granted {
                PushNotificationService.shared.registerForRemoteNotifications()
            }
            return granted
        } catch {
            notificationPermission = .denied
            return false
        }
    }

    func setDailyReminder(enabled: Bool) async {
        if enabled {
            let granted = await requestNotificationAuthorization()
            guard granted else {
                dailyReminderEnabled = false
                savePreferences()
                dailyReminderStatus = .failure("Notifications are off for Journal.")
                return
            }

            dailyReminderEnabled = true
            savePreferences()
            await scheduleDailyReminder()
        } else {
            dailyReminderEnabled = false
            savePreferences()
            UNUserNotificationCenter.current()
                .removePendingNotificationRequests(withIdentifiers: [reminderIdentifier])
            dailyReminderStatus = .idle
        }
    }

    func setReminderTime(_ date: Date) async {
        reminderTime = date
        savePreferences()
        if dailyReminderEnabled {
            await scheduleDailyReminder()
        }
    }

    private func scheduleDailyReminder() async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [reminderIdentifier])

        guard dailyReminderEnabled else {
            dailyReminderStatus = .idle
            return
        }

        registerNotificationCategory()

        let components = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
        let content = UNMutableNotificationContent()
        content.title = "Journal"
        content.body = prompt
        content.sound = .default
        content.categoryIdentifier = categoryIdentifier

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        let request = UNNotificationRequest(
            identifier: reminderIdentifier,
            content: content,
            trigger: trigger
        )

        do {
            try await center.add(request)
            let time = reminderTime.formatted(date: .omitted, time: .shortened)
            dailyReminderStatus = .success("Next prompt arrives at \(time).")
        } catch {
            dailyReminderStatus = .failure(
                "Could not schedule the prompt: \(error.localizedDescription)"
            )
        }
    }

    // MARK: - Calendar and reminders

    func addToCalendar(_ entry: JournalEntry) async -> ServiceStatus {
        do {
            let granted: Bool

            switch settings.calendarAccess {
            case .writeOnly:
                granted = try await eventStore.requestWriteOnlyAccessToEvents()
            case .fullAccess:
                granted = try await eventStore.requestFullAccessToEvents()
            }

            guard granted else {
                return .failure("Calendar access is off. Turn it on in Settings.")
            }

            guard let calendar = eventStore.defaultCalendarForNewEvents else {
                return .failure("No calendar is available to write to.")
            }

            let start = entry.createdAt > .now ? entry.createdAt : .now
            let event = EKEvent(eventStore: eventStore)
            event.calendar = calendar
            event.title = entry.displayTitle
            event.notes = entry.preview
            event.startDate = start
            event.endDate = start.addingTimeInterval(30 * 60)

            try eventStore.save(event, span: .thisEvent, commit: true)
            return .success("Added to \(calendar.title).")
        } catch {
            return .failure("Could not save the event: \(error.localizedDescription)")
        }
    }

    func addToReminders(_ entry: JournalEntry) async -> ServiceStatus {
        do {
            let granted = try await eventStore.requestFullAccessToReminders()
            guard granted else {
                return .failure("Reminders access is off. Turn it on in Settings.")
            }

            guard let list = eventStore.defaultCalendarForNewReminders() else {
                return .failure("No reminders list is available.")
            }

            let reminder = EKReminder(eventStore: eventStore)
            reminder.calendar = list
            reminder.title = entry.displayTitle
            reminder.notes = entry.preview
            reminder.dueDateComponents = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute],
                from: Date.now.addingTimeInterval(60 * 60)
            )

            try eventStore.save(reminder, commit: true)
            return .success("Reminder set for one hour from now.")
        } catch {
            return .failure("Could not save the reminder: \(error.localizedDescription)")
        }
    }
}