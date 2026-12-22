import SwiftUI
import UIKit

struct SetupView: View {
    @Bindable var store: JournalStore
    @Bindable var languageManager: LanguageManager
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var permissions = PermissionAccessService()
    @State private var syncStatus: ServiceStatus = .idle

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Metric.l) {
                    introduction
                    languageSection
                    journalSection
                    paperSection
                    reminderSection
                    calendarSection
                    syncSection
                    permissionSection
                }
                .padding(.horizontal, Metric.m)
                .padding(.vertical, Metric.l)
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
            .background(Color.paper.ignoresSafeArea())
            .navigationTitle("Setup")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .task {
                permissions.refresh()
                await store.refreshNotificationPermission()
            }
        }
    }

    private var introduction: some View {
        VStack(alignment: .leading, spacing: Metric.s) {
            Label("Make Journal yours", systemImage: "slider.horizontal.3")
                .font(.journalTitle)
                .foregroundStyle(Color.ink)
            Text("Choose what appears on the timeline, how calendar actions work, and which optional features Journal can access.")
                .font(.journalReading)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperCard()
    }

    private var languageSection: some View {
        SectionCard(title: "Language", systemImage: "globe") {
            Picker("App language", selection: languageBinding) {
                ForEach(AppLanguage.allCases) { language in
                    Text(language.nativeName)
                        .tag(language)
                }
            }
            .pickerStyle(.menu)
            .frame(minHeight: 44)

            Text("Journal updates immediately when you choose a language. Arabic also uses a right-to-left layout.")
                .font(.journalCaption)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            Text("The language selection is saved on this device and syncs through iCloud when it is available.")
                .font(.journalCaption)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var journalSection: some View {
        SectionCard(title: "Journal", systemImage: "book") {
            Toggle("Show today's writing prompt", isOn: writingPromptBinding)
                .tint(Color.accent)
                .font(.journalBody)

            Toggle("Show entry counts under dates", isOn: entryCountBinding)
                .tint(Color.accent)
                .font(.journalBody)

            VStack(alignment: .leading, spacing: Metric.xs) {
                Text("Timeline when Journal opens")
                    .font(.journalBody)
                    .foregroundStyle(Color.ink)

                Picker("Timeline when Journal opens", selection: startingTimelineBinding) {
                    ForEach(StartingTimeline.allCases) { option in
                        Label(
                            JournalLocalization.localized(option.title),
                            systemImage: option.symbol
                        )
                        .tag(option)
                    }
                }
                .pickerStyle(.segmented)
            }

            Text("These preferences are saved on this device and sync through iCloud when it is available.")
                .font(.journalCaption)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var paperSection: some View {
        SectionCard(
            title: featureText("Paper & Pencil"),
            systemImage: "pencil.and.ruler"
        ) {
            Picker(selection: noteBackgroundBinding) {
                ForEach(NoteBackgroundStyle.allCases) { style in
                    SwiftUI.Label {
                        SwiftUI.Text(
                            verbatim: featureText(style.titleSource)
                        )
                    } icon: {
                        Image(systemName: style.symbol)
                    }
                    .tag(style)
                }
            } label: {
                SwiftUI.Text(
                    verbatim: featureText("Note background")
                )
            }
            .pickerStyle(.menu)
            .frame(minHeight: 44)

            NotePaperPreview(style: store.settings.noteBackground)

            SwiftUI.Text(
                verbatim: featureText(
                    "Choose the paper used while typing and drawing. Typed text follows the ruled lines."
                )
            )
            .font(.journalCaption)
            .foregroundStyle(Color.inkSoft)
            .fixedSize(horizontal: false, vertical: true)

            Divider()
                .overlay(Color.rule)

            Toggle(isOn: pencilEnabledBinding) {
                SwiftUI.Text(
                    verbatim: featureText("Show Pencil on timeline")
                )
                .font(.journalBody)
            }
            .tint(Color.accent)

            SwiftUI.Text(
                verbatim: featureText(
                    "When enabled, a Pencil button appears on the timeline so you can start a drawing note quickly."
                )
            )
            .font(.journalCaption)
            .foregroundStyle(Color.inkSoft)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var reminderSection: some View {
        SectionCard(title: "Daily prompt", systemImage: "bell.badge") {
            Toggle("Remind me once a day", isOn: reminderBinding)
                .tint(Color.accent)
                .font(.journalBody)

            if store.dailyReminderEnabled {
                DatePicker(
                    "Reminder time",
                    selection: reminderTimeBinding,
                    displayedComponents: .hourAndMinute
                )
                .font(.journalBody)
            }

            if store.notificationPermission == .denied {
                settingsHint(
                    "Notifications are off for Journal. Turn them on in Settings to receive the daily prompt."
                )
            } else {
                serviceStatus(store.dailyReminderStatus)
            }

            Text("Notification permission is requested only when you turn on the daily prompt. Journal also registers for remote notifications after permission is granted.")
                .font(.journalCaption)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var calendarSection: some View {
        SectionCard(title: "Calendar actions", systemImage: "calendar.badge.plus") {
            Picker("Calendar access", selection: calendarAccessBinding) {
                ForEach(CalendarAccessPreference.allCases) { preference in
                    Text(JournalLocalization.localized(preference.title))
                        .tag(preference)
                }
            }
            .pickerStyle(.menu)

            Text(JournalLocalization.localized(store.settings.calendarAccess.explanation))
                .font(.journalCaption)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            Text("Journal requests the selected level only when you add an entry to Calendar or explicitly allow it below.")
                .font(.journalCaption)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var syncSection: some View {
        SectionCard(title: "iCloud", systemImage: "icloud") {
            Text(store.syncSummary)
                .font(.journalBody)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)

            Text("Entry text, entry details, and Journal preferences use private iCloud key-value storage. Photos and voice recordings stay on the device where they were added.")
                .font(.journalCaption)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            serviceStatus(syncStatus)

            Button {
                Task {
                    syncStatus = .working
                    await store.refreshFromCloud()

                    switch store.syncState {
                    case .synced:
                        syncStatus = .success("Journal and its settings are up to date.")
                    case .localOnly:
                        syncStatus = .success("Journal is saved on this device.")
                    case .iCloudUnavailable(let message), .failed(let message):
                        syncStatus = .failure(message)
                    }
                }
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

    private var permissionSection: some View {
        SectionCard(title: "Optional access", systemImage: "hand.raised") {
            Text("Permissions are requested only after you choose Allow or use the related feature. Denied permissions can be changed in the Settings app.")
                .font(.journalCaption)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(JournalPermissionKind.allCases) { kind in
                PermissionSetupRow(
                    kind: kind,
                    state: permissions.state(for: kind),
                    onRequest: {
                        Task {
                            await permissions.request(kind)
                        }
                    },
                    onOpenSettings: openSettings
                )

                if kind != JournalPermissionKind.allCases.last {
                    Divider()
                        .overlay(Color.rule)
                }
            }

            Divider()
                .overlay(Color.rule)

            HStack(alignment: .top, spacing: Metric.s) {
                Image(systemName: "photo.on.rectangle")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.accent)
                    .frame(width: 28)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: Metric.xxs) {
                    Text("Photo Library")
                        .font(.journalBody.weight(.semibold))
                        .foregroundStyle(Color.ink)
                    Text("Journal uses Apple's photo picker. You choose individual photos without granting broad library access.")
                        .font(.journalCaption)
                        .foregroundStyle(Color.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                    Label("No library permission needed", systemImage: "checkmark.circle.fill")
                        .font(.journalCaption)
                        .foregroundStyle(Color.moss)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    private var languageBinding: Binding<AppLanguage> {
        Binding(
            get: { languageManager.selectedLanguage },
            set: { language in
                languageManager.select(language)
                store.refreshPrompt()

                if store.dailyReminderEnabled {
                    Task {
                        await store.setReminderTime(store.reminderTime)
                    }
                }
            }
        )
    }

    private var writingPromptBinding: Binding<Bool> {
        Binding(
            get: { store.settings.showsWritingPrompt },
            set: { store.setShowsWritingPrompt($0) }
        )
    }

    private var entryCountBinding: Binding<Bool> {
        Binding(
            get: { store.settings.showsEntryCounts },
            set: { store.setShowsEntryCounts($0) }
        )
    }

    private var startingTimelineBinding: Binding<StartingTimeline> {
        Binding(
            get: { store.settings.startingTimeline },
            set: { store.setStartingTimeline($0) }
        )
    }

    private var calendarAccessBinding: Binding<CalendarAccessPreference> {
        Binding(
            get: { store.settings.calendarAccess },
            set: { store.setCalendarAccess($0) }
        )
    }

    private var noteBackgroundBinding: Binding<NoteBackgroundStyle> {
        Binding(
            get: { store.settings.noteBackground },
            set: { style in
                updatePaperSettings {
                    $0.noteBackground = style
                }
            }
        )
    }

    private var pencilEnabledBinding: Binding<Bool> {
        Binding(
            get: { store.settings.pencilEnabled },
            set: { enabled in
                updatePaperSettings {
                    $0.pencilEnabled = enabled
                }
            }
        )
    }

    private var reminderBinding: Binding<Bool> {
        Binding(
            get: { store.dailyReminderEnabled },
            set: { enabled in
                Task {
                    await store.setDailyReminder(enabled: enabled)
                }
            }
        )
    }

    private var reminderTimeBinding: Binding<Date> {
        Binding(
            get: { store.reminderTime },
            set: { date in
                Task {
                    await store.setReminderTime(date)
                }
            }
        )
    }

    private func updatePaperSettings(
        _ update: (inout JournalSettings) -> Void
    ) {
        var settings = store.settings
        update(&settings)
        store.settings = settings

        // Existing settings persistence also saves and syncs all fields.
        store.setShowsWritingPrompt(settings.showsWritingPrompt)
    }

    private func featureText(_ source: String) -> String {
        PaperFeatureLocalization.localized(source, locale: locale)
    }

    @ViewBuilder
    private func serviceStatus(_ status: ServiceStatus) -> some View {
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

    private func settingsHint(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: Metric.xs) {
            Label(text, systemImage: "exclamationmark.triangle.fill")
                .font(.journalCaption)
                .foregroundStyle(Color.seal)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: openSettings) {
                Label("Open Settings", systemImage: "gear")
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
            }
            .buttonStyle(.bordered)
            .tint(Color.accent)
        }
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else {
            return
        }
        UIApplication.shared.open(url)
    }
}

private struct PermissionSetupRow: View {
    let kind: JournalPermissionKind
    let state: JournalPermissionState
    var onRequest: () -> Void
    var onOpenSettings: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Metric.s) {
            Image(systemName: kind.symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.accent)
                .frame(width: 28)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Metric.xs) {
                Text(kind.title)
                    .font(.journalBody.weight(.semibold))
                    .foregroundStyle(Color.ink)

                Text(kind.explanation)
                    .font(.journalCaption)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)

                statusContent
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var statusContent: some View {
        switch state {
        case .authorized:
            Label("Allowed", systemImage: "checkmark.circle.fill")
                .font(.journalCaption)
                .foregroundStyle(Color.moss)

        case .working:
            HStack(spacing: Metric.xs) {
                ProgressView()
                    .controlSize(.small)
                Text("Requesting…")
                    .font(.journalCaption)
                    .foregroundStyle(Color.inkSoft)
            }

        case .denied:
            VStack(alignment: .leading, spacing: Metric.xs) {
                Label(
                    "Access was denied. You can enable it in Settings.",
                    systemImage: "xmark.circle.fill"
                )
                .font(.journalCaption)
                .foregroundStyle(Color.seal)
                .fixedSize(horizontal: false, vertical: true)

                Button(action: onOpenSettings) {
                    Label("Open Settings", systemImage: "gear")
                        .frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
                .tint(Color.accent)
            }

        case .restricted:
            VStack(alignment: .leading, spacing: Metric.xs) {
                Label(
                    "Access is restricted on this device.",
                    systemImage: "exclamationmark.triangle.fill"
                )
                .font(.journalCaption)
                .foregroundStyle(Color.seal)
                .fixedSize(horizontal: false, vertical: true)

                Button(action: onOpenSettings) {
                    Label("Open Settings", systemImage: "gear")
                        .frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
                .tint(Color.accent)
            }

        case .unknown:
            Button(action: onRequest) {
                Label("Allow", systemImage: "checkmark.shield")
                    .frame(minHeight: 44)
            }
            .buttonStyle(.bordered)
            .tint(Color.accent)

        case .failed(let message):
            VStack(alignment: .leading, spacing: Metric.xs) {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .font(.journalCaption)
                    .foregroundStyle(Color.seal)
                    .fixedSize(horizontal: false, vertical: true)

                Button("Try Again", action: onRequest)
                    .buttonStyle(.bordered)
                    .tint(Color.accent)
                    .frame(minHeight: 44)
            }
        }
    }
}