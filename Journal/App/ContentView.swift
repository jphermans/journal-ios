import Foundation
import SwiftUI

// Workspace inspection:
// pwd: /Users/jphermans/Developer/Journal
// ls: AgentNotes, build, Journal, Journal.iosproject, Journal.xcodeproj, project.yml, README.md

enum EditorRoute: Identifiable {
    case new
    case edit(JournalEntry)

    var id: String {
        switch self {
        case .new:
            return "new-entry"
        case .edit(let entry):
            return entry.id.uuidString
        }
    }

    var entry: JournalEntry? {
        switch self {
        case .new:
            return nil
        case .edit(let entry):
            return entry
        }
    }
}

struct ContentView: View {
    private static let splashSeconds: TimeInterval = 2.5

    @State private var store = JournalStore()
    @State private var languageManager = LanguageManager()
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var editorRoute: EditorRoute?
    @State private var showSetup = false
    @State private var showAbout = false
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var showsSplash = true

    var body: some View {
        ZStack {
            if showsSplash {
                SplashView(duration: Self.splashSeconds)
                    .transition(.opacity)
                    .zIndex(1)
            } else {
                journalRoot
                    .transition(.opacity)
            }
        }
        .environment(\.locale, languageManager.locale)
        .environment(\.layoutDirection, languageManager.layoutDirection)
        .id(languageManager.selectedLanguage.id)
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.35),
            value: showsSplash
        )
        .tint(Color.accent)
        .task {
            await store.start()
        }
        .task {
            await finishSplashAfterDelay()
        }
        .sheet(item: $editorRoute) { route in
            EntryEditorView(store: store, entry: route.entry)
        }
        .sheet(isPresented: $showSetup) {
            SetupView(
                store: store,
                languageManager: languageManager
            )
        }
        .sheet(isPresented: $showAbout) {
            AboutView(store: store)
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else { return }

            Task { @MainActor in
                await refreshCloudState()
                await store.refreshNotificationPermission()
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: NSUbiquitousKeyValueStore.didChangeExternallyNotification
            )
        ) { _ in
            Task { @MainActor in
                await refreshCloudState()
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: Notification.Name.NSUbiquityIdentityDidChange
            )
        ) { _ in
            // Signing in or out of iCloud mid-session changes what key-value storage can read.
            Task { @MainActor in
                await refreshCloudState()
            }
        }
    }

    @ViewBuilder
    private var journalRoot: some View {
        if horizontalSizeClass == .regular {
            NavigationSplitView(columnVisibility: $columnVisibility) {
                JournalSidebar(
                    store: store,
                    onOpenSetup: { showSetup = true },
                    onOpenAbout: { showAbout = true }
                )
                .navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 340)
            } detail: {
                NavigationStack {
                    timeline
                }
            }
        } else {
            NavigationStack {
                timeline
            }
        }
    }

    private var timeline: some View {
        TimelineView(
            store: store,
            onCompose: { editorRoute = .new },
            onEdit: { entry in editorRoute = .edit(entry) },
            onOpenSetup: { showSetup = true },
            onOpenAbout: { showAbout = true }
        )
    }

    @MainActor
    private func refreshCloudState() async {
        languageManager.refreshFromCloud()
        store.refreshPrompt()
        await store.refreshFromCloud()
    }

    @MainActor
    private func finishSplashAfterDelay() async {
        do {
            try await Task.sleep(for: .seconds(Self.splashSeconds))
        } catch {
            return
        }

        guard !Task.isCancelled else { return }
        showsSplash = false
    }
}

private struct JournalSidebar: View {
    let store: JournalStore
    var onOpenSetup: () -> Void
    var onOpenAbout: () -> Void

    var body: some View {
        List {
            Section("Show") {
                ForEach(TimelineFilter.allCases) { filter in
                    Button {
                        store.filter = filter
                    } label: {
                        HStack(spacing: Metric.s) {
                            Label(filter.title, systemImage: filter.symbol)
                                .foregroundStyle(Color.ink)
                            Spacer(minLength: Metric.xs)
                            if store.filter == filter {
                                Image(systemName: "checkmark")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(Color.accent)
                            }
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(store.filter == filter ? .isSelected : [])
                }
            }

            Section("At a glance") {
                LabeledContent("Entries", value: "\(store.entries.count)")
                LabeledContent("Words written", value: "\(store.totalWords)")
                LabeledContent("Storage", value: store.syncSummary)
            }

            Section("Journal") {
                Button(action: onOpenSetup) {
                    Label("Setup", systemImage: "slider.horizontal.3")
                        .frame(minHeight: 44)
                }
                .keyboardShortcut(",", modifiers: .command)

                Button(action: onOpenAbout) {
                    Label("About Journal", systemImage: "info.circle")
                        .frame(minHeight: 44)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.paper.ignoresSafeArea())
        .navigationTitle("Journal")
    }
}