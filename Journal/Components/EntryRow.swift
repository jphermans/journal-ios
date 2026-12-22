import SwiftUI

struct EntryRow: View {
    let entry: JournalEntry

    var body: some View {
        HStack(alignment: .top, spacing: Metric.s) {
            StampBadge(mood: entry.mood)
            VStack(alignment: .leading, spacing: Metric.xxs) {
                Text(entry.createdAt, format: .dateTime.hour().minute())
                    .font(.journalCaption)
                    .foregroundStyle(Color.inkSoft)
                Text(entry.displayTitle)
                    .font(.journalHeading)
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.leading)
                if !entry.preview.isEmpty {
                    Text(entry.preview)
                        .font(.journalBody)
                        .foregroundStyle(Color.inkSoft)
                        .multilineTextAlignment(.leading)
                        .lineLimit(3)
                }
                accessories
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Metric.m)
        .background(
            Color.surface,
            in: RoundedRectangle(
                cornerRadius: Metric.cardRadius,
                style: .continuous
            )
        )
        .overlay(
            RoundedRectangle(
                cornerRadius: Metric.cardRadius,
                style: .continuous
            )
            .strokeBorder(Color.rule, lineWidth: 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private var accessories: some View {
        let hasPhotos = !entry.photoFiles.isEmpty
        let hasVoice = entry.voiceFile != nil

        if hasPhotos || hasVoice {
            HStack(spacing: Metric.s) {
                if hasPhotos {
                    Label("\(entry.photoFiles.count)", systemImage: "photo")
                        .accessibilityLabel(localizedPhotoCount)
                }

                if hasVoice {
                    Label("Voice note", systemImage: "waveform")
                }
            }
            .font(.journalCaption)
            .foregroundStyle(Color.inkSoft)
            .padding(.top, Metric.xxs)
        }
    }

    private var localizedPhotoCount: String {
        let key = entry.photoFiles.count == 1
            ? "count.photo.one"
            : "count.photo.other"
        return JournalLocalization.format(
            key,
            "\(entry.photoFiles.count)"
        )
    }

    private var accessibilityText: String {
        var parts = [
            JournalLocalization.format(
                "accessibility.mood",
                entry.mood.label
            ),
            entry.displayTitle
        ]

        if !entry.preview.isEmpty {
            parts.append(entry.preview)
        }

        if !entry.photoFiles.isEmpty {
            parts.append(localizedPhotoCount)
        }

        if entry.voiceFile != nil {
            parts.append(JournalLocalization.localized("Voice note"))
        }

        return parts.joined(separator: ". ")
    }
}