import SwiftUI

struct TimelineView: View {
    @Bindable var store: JournalStore
    var onCompose: () -> Void
    var onEdit: (JournalEntry) -> Void
    var onOpenSetup: () -> Void
    var onOpenAbout: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Metric.l) {
                if store.settings.showsWritingPrompt {
                    PromptCard(prompt: store.prompt, onWrite: onCompose)
                }

                if store.entries.isEmpty {
                    emptyJournal
                } else if store.filteredEntries.isEmpty {
                    emptyFilter
                } else {
                    ForEach(store.groupedEntries) { group in
                        VStack(alignment: .leading, spacing: Metric.s) {
                            dayHeader(group.day, count: group.entries.count)
                            ForEach(group.entries) { entry in
                                Button {
                                    onEdit(entry)
                                } label: {
                                    EntryRow(entry: entry)
                                }
                                .buttonStyle(.plain)
                                .hoverEffect(.highlight)
                                .contextMenu {
                                    Button {
                                        onEdit(entry)
                                    } label: {
                                        Label("Edit Entry", systemImage: "pencil")
                                    }
                                }
                                .accessibilityHint("Opens this entry for editing")
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Metric.m)
            .padding(.vertical, Metric.l)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .background(Color.paper.ignoresSafeArea())
        .scrollDismissesKeyboard(.interactively)
        .searchable(text: $store.searchText, prompt: "Search entries")
        .navigationTitle("Journal")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                filterMenu
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                if store.settings.pencilEnabled {
                    Button(action: onCompose) {
                        SwiftUI.Label {
                            SwiftUI.Text(
                                verbatim: featureText("Pencil")
                            )
                        } icon: {
                            Image(systemName: "pencil.tip.crop.circle")
                        }
                    }
                    .keyboardShortcut(
                        "n",
                        modifiers: [.command, .shift]
                    )
                    .accessibilityLabel(
                        SwiftUI.Text(
                            verbatim: featureText("Start a Pencil note")
                        )
                    )
                }

                Button(action: onCompose) {
                    Label("New entry", systemImage: "square.and.pencil")
                }
                .keyboardShortcut("n", modifiers: .command)

                Menu {
                    Button(action: onOpenSetup) {
                        Label("Setup", systemImage: "slider.horizontal.3")
                    }
                    .keyboardShortcut(",", modifiers: .command)

                    Button(action: onOpenAbout) {
                        Label("About Journal", systemImage: "info.circle")
                    }

                    Button {
                        Task {
                            await store.refreshFromCloud()
                        }
                    } label: {
                        Label("Check storage", systemImage: "arrow.clockwise")
                    }
                } label: {
                    Label("More", systemImage: "ellipsis.circle")
                }
                .accessibilityLabel("More options")
            }
        }
    }

    private var filterMenu: some View {
        Menu {
            Picker("Show", selection: $store.filter) {
                ForEach(TimelineFilter.allCases) { filter in
                    Label(filter.title, systemImage: filter.symbol).tag(filter)
                }
            }
        } label: {
            Label(store.filter.title, systemImage: "line.3.horizontal.decrease.circle")
        }
        .accessibilityLabel("Filter entries")
    }

    private func dayHeader(_ day: Date, count: Int) -> some View {
        VStack(alignment: .leading, spacing: Metric.xxs) {
            Text(day, format: .dateTime.weekday(.wide).day().month(.wide))
                .font(.journalTitle)
                .foregroundStyle(Color.ink)

            if store.settings.showsEntryCounts {
                Text(count == 1 ? "1 entry" : "\(count) entries")
                    .font(.journalCaption)
                    .foregroundStyle(Color.inkSoft)
            }

            Rectangle()
                .fill(Color.rule)
                .frame(height: 1)
                .padding(.top, Metric.xxs)
        }
        .accessibilityElement(children: .combine)
    }

    private var emptyJournal: some View {
        ContentUnavailableView {
            Label("No entries yet", systemImage: "book.closed")
        } description: {
            Text("Write about today, attach a photo, or record a voice note. Everything stays private on your device.")
        } actions: {
            Button("Write today's entry", action: onCompose)
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Metric.l)
    }

    private var emptyFilter: some View {
        ContentUnavailableView {
            Label("Nothing matches", systemImage: "line.3.horizontal.decrease.circle")
        } description: {
            Text("No entries match this filter or search.")
        } actions: {
            Button("Show all entries") {
                store.filter = .all
                store.searchText = ""
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Metric.l)
    }

    private func featureText(_ source: String) -> String {
        PaperFeatureLocalization.localized(source, locale: locale)
    }
}

private struct PromptCard: View {
    let prompt: String
    var onWrite: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Metric.s) {
            Text("Today's prompt")
                .font(.journalCaption)
                .foregroundStyle(Color.inkSoft)
            Text(prompt)
                .font(.journalTitle)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onWrite) {
                Label("Write", systemImage: "pencil.line")
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Metric.l)
        .background(
            Color.accent.opacity(0.08),
            in: RoundedRectangle(cornerRadius: Metric.cardRadius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Metric.cardRadius, style: .continuous)
                .strokeBorder(Color.accent.opacity(0.25), lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
    }
}