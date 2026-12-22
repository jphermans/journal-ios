import Foundation
import UIKit

enum Mood: String, Codable, CaseIterable, Identifiable, Hashable {
    case grateful
    case steady
    case curious
    case energized
    case tired
    case heavy

    var id: String { rawValue }

    var label: String {
        switch self {
        case .grateful:
            return JournalLocalization.localized("Grateful")
        case .steady:
            return JournalLocalization.localized("Steady")
        case .curious:
            return JournalLocalization.localized("Curious")
        case .energized:
            return JournalLocalization.localized("Energized")
        case .tired:
            return JournalLocalization.localized("Tired")
        case .heavy:
            return JournalLocalization.localized("Heavy")
        }
    }

    var symbol: String {
        switch self {
        case .grateful: return "sun.max"
        case .steady: return "water.waves"
        case .curious: return "magnifyingglass"
        case .energized: return "bolt"
        case .tired: return "moon"
        case .heavy: return "cloud.rain"
        }
    }
}

enum TimelineFilter: Hashable, Identifiable, CaseIterable {
    case all
    case recent
    case mood(Mood)

    static var allCases: [TimelineFilter] {
        [.all, .recent] + Mood.allCases.map(TimelineFilter.mood)
    }

    var id: String {
        switch self {
        case .all: return "all"
        case .recent: return "recent"
        case .mood(let mood): return "mood-\(mood.rawValue)"
        }
    }

    var title: String {
        switch self {
        case .all:
            return JournalLocalization.localized("All entries")
        case .recent:
            return JournalLocalization.localized("Last 7 days")
        case .mood(let mood):
            return mood.label
        }
    }

    var symbol: String {
        switch self {
        case .all: return "books.vertical"
        case .recent: return "calendar"
        case .mood(let mood): return mood.symbol
        }
    }
}

struct JournalEntry: Identifiable, Codable, Hashable {
    var id = UUID()
    var createdAt = Date.now
    var updatedAt = Date.now
    var title = ""
    var body = ""
    var mood: Mood = .steady
    var photoFiles: [String] = []
    var voiceFile: String?
    var transcript = ""

    var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        let firstLine = body
            .split(whereSeparator: \.isNewline)
            .first
            .map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
        if firstLine.isEmpty {
            return JournalLocalization.localized(
                photoFiles.isEmpty ? "Untitled entry" : "Photo entry"
            )
        }
        return firstLine.count > 48 ? String(firstLine.prefix(48)) + "…" : firstLine
    }

    var preview: String {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return transcript.isEmpty ? "" : transcript
        }
        return trimmed.count > 180 ? String(trimmed.prefix(180)) + "…" : trimmed
    }

    var wordCount: Int {
        body.split { $0.isWhitespace || $0.isNewline }.count
    }

    var hasContent: Bool {
        let hasText = !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return hasText || !photoFiles.isEmpty || voiceFile != nil
    }
}

struct DayGroup: Identifiable {
    let day: Date
    let entries: [JournalEntry]

    var id: Date { day }
}

enum JournalPrompt {
    static let all: [String] = [
        "What held most of your attention today?",
        "Which small thing went better than you expected?",
        "Who did you talk to, and what stayed with you?",
        "What would you like tomorrow to feel like?",
        "What did you learn that you did not know this morning?",
        "Where did you spend your energy today?",
        "What are you carrying that you could set down?"
    ]

    static func prompt(for date: Date) -> String {
        guard !all.isEmpty else { return "" }
        let day = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1
        return JournalLocalization.localized(all[abs(day) % all.count])
    }
}

enum MediaStore {
    static let documents: URL = FileManager.default
        .urls(for: .documentDirectory, in: .userDomainMask)
        .first ?? URL(fileURLWithPath: NSTemporaryDirectory())

    static let photosDirectory = documents.appendingPathComponent("Photos", isDirectory: true)
    static let audioDirectory = documents.appendingPathComponent("Audio", isDirectory: true)

    static func prepareDirectories() {
        let manager = FileManager.default
        try? manager.createDirectory(at: photosDirectory, withIntermediateDirectories: true)
        try? manager.createDirectory(at: audioDirectory, withIntermediateDirectories: true)
    }

    static func savePhoto(_ image: UIImage) -> String? {
        prepareDirectories()
        guard let data = image.scaledToMaxDimension(1600).jpegData(compressionQuality: 0.8) else {
            return nil
        }
        let name = UUID().uuidString + ".jpg"
        do {
            try data.write(to: photosDirectory.appendingPathComponent(name), options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    static func photoURL(named name: String) -> URL {
        photosDirectory.appendingPathComponent(name)
    }

    static func photo(named name: String) -> UIImage? {
        UIImage(contentsOfFile: photoURL(named: name).path)
    }

    static func audioURL(named name: String) -> URL {
        audioDirectory.appendingPathComponent(name)
    }

    static func newAudioURL() -> URL {
        prepareDirectories()
        return audioDirectory.appendingPathComponent(UUID().uuidString + ".m4a")
    }

    static func deletePhoto(named name: String) {
        try? FileManager.default.removeItem(at: photoURL(named: name))
    }

    static func deleteAudio(named name: String) {
        try? FileManager.default.removeItem(at: audioURL(named: name))
    }
}

extension UIImage {
    func scaledToMaxDimension(_ maxDimension: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxDimension, longest > 0 else { return self }
        let scale = maxDimension / longest
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: newSize, format: format)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}