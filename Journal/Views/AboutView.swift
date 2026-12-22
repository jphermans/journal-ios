import SwiftUI
import UIKit

struct AboutView: View {
    @Bindable var store: JournalStore
    @Environment(\.dismiss) private var dismiss
    @State private var syncStatus: ServiceStatus = .idle

    private static let website = URL(string: "https://www.jphsystems.io")

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Metric.l) {
                    identityHeader
                    freeSection
                    syncSection
                    reminderSection
                    privacySection
                    permissionsSection
                    developerFooter
                }
                .padding(.horizontal, Metric.m)
                .padding(.vertical, Metric.l)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .background(Color.paper.ignoresSafeArea())
            .navigationTitle("About")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    // MARK: - Sections

    private var identityHeader: some View {
        VStack(alignment: .leading, spacing: Metric.m) {
            HStack(alignment: .center, spacing: Metric.m) {
                JournalLogo()
                VStack(alignment: .leading, spacing: Metric.xxs) {
                    Text("Journal")
                        .font(.journalDisplay)
                        .foregroundStyle(Color.ink)
                    Text("by JPH Systems")
                        .font(.journalHeading)
                        .foregroundStyle(Color.accent)
                    Text(versionText)
                        .font(.journalCaption)
                        .foregroundStyle(Color.inkSoft)
                }
            }
            Text("A notebook for the few lines you want to keep. Write, attach a photo, record a voice note, and send an entry to your calendar or reminders when it needs to show up later.")
                .font(.journalReading)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Journal by JPH Systems, \(versionText)")
    }

    private var freeSection: some View {
        SectionCard(title: "Free and complete", systemImage: "checkmark.seal") {
            Text("Every feature is open from the first launch. No subscription, no entry limit, no advertising and no account to create.")
                .font(.journalBody)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(entrySummary)
                .font(.journalCaption)
                .foregroundStyle(Color.inkSoft)
        }
    }

    private var syncSection: some View {
        SectionCard(title: "iCloud sync", systemImage: "icloud") {
            Text(store.syncSummary)
                .font(.journalBody)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            syncExplanation
            statusRow(syncStatus)
            Button {
                Task { await runSync() }
            } label: {
                Label("Sync now", systemImage: "arrow.clockwise.icloud")
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
            }
            .buttonStyle(.bordered)
            .tint(Color.accent)
            .disabled(syncStatus == .working)
        }
    }

    @ViewBuilder private var syncExplanation: some View {
        switch store.syncState {
        case .iCloudUnavailable(let message):
            Text(message)
                .font(.journalCaption)
                .foregroundStyle(Color.seal)
                .fixedSize(horizontal: false, vertical: true)
        case .failed(let message):
            Text(message)
                .font(.journalCaption)
                .foregroundStyle(Color.seal)
                .fixedSize(horizontal: false, vertical: true)
        case .localOnly:
            Text("Journal is ready to sync entry text and details through your private iCloud key-value storage. Photos and voice recordings stay on the device where you added them.")
                .font(.journalCaption)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        case .synced:
            Text("Entry text and details are up to date in iCloud. Photos and voice recordings remain stored locally on the device where you added them.")
                .font(.journalCaption)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var reminderSection: some View {
        SectionCard(title: "Daily prompt", systemImage: "bell.badge") {
            Toggle(isOn: reminderBinding) {
                Text("Remind me once a day")
                    .font(.journalBody)
                    .foregroundStyle(Color.ink)
            }
            .tint(Color.accent)
            if store.dailyReminderEnabled {
                DatePicker("Time", selection: timeBinding, displayedComponents: .hourAndMinute)
                    .font(.journalBody)
                    .foregroundStyle(Color.ink)
            }
            if store.notificationPermission == .denied {
                SettingsHint(text: "Notifications are off for Journal. Turn them on in Settings to get the daily prompt.")
            } else {
                statusRow(store.dailyReminderStatus)
            }
        }
    }

    private var privacySection: some View {
        SectionCard(title: "What stays private", systemImage: "lock") {
            Text("Entries are stored in the app's private Documents folder, and their text and details sync through iCloud key-value storage when iCloud is available. Photos and voice recordings stay locally on the device where you added them. There is no analytics, no advertising and no third-party service.")
                .font(.journalBody)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var permissionsSection: some View {
        SectionCard(title: "Permissions", systemImage: "hand.raised") {
            permissionRow("camera", "Camera, for taking a photo inside an entry.")
            permissionRow("mic", "Microphone and speech recognition, for voice notes and their text.")
            permissionRow("photo.on.rectangle", "Photos, chosen through the system picker, which needs no library permission.")
            permissionRow("calendar", "Write-only Calendar access and Reminders access, requested only when you choose those actions.")
            permissionRow("bell", "Notifications, only when you turn on the daily prompt.")
        }
    }

    private var developerFooter: some View {
        VStack(alignment: .leading, spacing: Metric.s) {
            Text("Built by JPH Systems.")
                .font(.journalHeading)
                .foregroundStyle(Color.ink)
            if let url = Self.website {
                Link(destination: url) {
                    Label("jphsystems.io", systemImage: "globe")
                        .font(.journalBody.weight(.semibold))
                        .frame(minHeight: 44)
                }
                .foregroundStyle(Color.accent)
            }
            Text("Send bug reports and feature requests through the website.")
                .font(.journalCaption)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperCard()
    }

    // MARK: - Helpers

    private var versionText: String {
        let short = Bundle.main.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String ?? "1.0"
        let build = Bundle.main.object(
            forInfoDictionaryKey: "CFBundleVersion"
        ) as? String ?? "1"
        return "Version \(short) (\(build))"
    }

    private var entrySummary: String {
        let entryWord = store.entries.count == 1 ? "entry" : "entries"
        let wordWord = store.totalWords == 1 ? "word" : "words"
        return "\(store.entries.count) \(entryWord) and \(store.totalWords) \(wordWord) written so far."
    }

    private var reminderBinding: Binding<Bool> {
        Binding(
            get: { store.dailyReminderEnabled },
            set: { newValue in
                Task { await store.setDailyReminder(enabled: newValue) }
            }
        )
    }

    private var timeBinding: Binding<Date> {
        Binding(
            get: { store.reminderTime },
            set: { newValue in
                Task { await store.setReminderTime(newValue) }
            }
        )
    }

    private func permissionRow(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: Metric.s) {
            Image(systemName: symbol)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.accent)
                .frame(width: 22)
                .accessibilityHidden(true)
            Text(text)
                .font(.journalBody)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func statusRow(_ status: ServiceStatus) -> some View {
        switch status {
        case .idle:
            EmptyView()
        case .working:
            HStack(spacing: Metric.xs) {
                ProgressView()
                    .controlSize(.small)
                Text("Working…")
                    .font(.journalCaption)
                    .foregroundStyle(Color.inkSoft)
            }
        case .success(let message):
            Label(message, systemImage: "checkmark.circle.fill")
                .font(.journalCaption)
                .foregroundStyle(Color.moss)
        case .failure(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .font(.journalCaption)
                .foregroundStyle(Color.seal)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func runSync() async {
        syncStatus = .working
        await store.refreshFromCloud()

        switch store.syncState {
        case .iCloudUnavailable(let message):
            syncStatus = .failure(message)
        case .failed(let message):
            syncStatus = .failure(message)
        case .localOnly:
            syncStatus = .success("Journal is saved on this device and ready for iCloud.")
        case .synced:
            syncStatus = .success("Journal entry text and details are up to date in iCloud.")
        }
    }
}

private struct JournalLogo: View {
    var size: CGFloat = 72

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(Color.seal)
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .strokeBorder(Color.paper.opacity(0.4), lineWidth: 1.5)
                .padding(4)
            Text("J")
                .font(.system(size: size * 0.5, weight: .bold, design: .serif))
                .foregroundStyle(Color.paper)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct SettingsHint: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: Metric.xs) {
            Label(text, systemImage: "exclamationmark.triangle.fill")
                .font(.journalCaption)
                .foregroundStyle(Color.seal)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            } label: {
                Label("Open Settings", systemImage: "gear")
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
            }
            .buttonStyle(.bordered)
            .tint(Color.accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}