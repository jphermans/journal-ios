import Foundation

enum StartingTimeline: String, Codable, CaseIterable, Identifiable {
    case allEntries
    case recentEntries

    var id: String { rawValue }

    var title: String {
        switch self {
        case .allEntries:
            return "All entries"
        case .recentEntries:
            return "Last 7 days"
        }
    }

    var symbol: String {
        switch self {
        case .allEntries:
            return "books.vertical"
        case .recentEntries:
            return "calendar"
        }
    }

    var timelineFilter: TimelineFilter {
        switch self {
        case .allEntries:
            return .all
        case .recentEntries:
            return .recent
        }
    }
}

enum CalendarAccessPreference: String, Codable, CaseIterable, Identifiable {
    case writeOnly
    case fullAccess

    var id: String { rawValue }

    var title: String {
        switch self {
        case .writeOnly:
            return "Add events only"
        case .fullAccess:
            return "Full calendar access"
        }
    }

    var explanation: String {
        switch self {
        case .writeOnly:
            return "Journal can add an entry to your calendar without reading existing events."
        case .fullAccess:
            return "Journal can access calendar events when you explicitly use a calendar action."
        }
    }
}

enum NoteBackgroundStyle: String, Codable, CaseIterable, Identifiable {
    case ruled
    case grid
    case dotted
    case plain

    var id: String { rawValue }

    var titleSource: String {
        switch self {
        case .ruled:
            return "Ruled lines"
        case .grid:
            return "Square grid"
        case .dotted:
            return "Dotted paper"
        case .plain:
            return "Plain paper"
        }
    }

    var symbol: String {
        switch self {
        case .ruled:
            return "line.3.horizontal"
        case .grid:
            return "squareshape.split.3x3"
        case .dotted:
            return "circle.grid.3x3"
        case .plain:
            return "doc"
        }
    }
}

struct JournalSettings: Codable, Equatable {
    var showsWritingPrompt = true
    var showsEntryCounts = true
    var startingTimeline: StartingTimeline = .allEntries
    var calendarAccess: CalendarAccessPreference = .writeOnly
    var noteBackground: NoteBackgroundStyle = .ruled
    var pencilEnabled = false
    var updatedAt = Date.distantPast

    init() {}

    private enum CodingKeys: String, CodingKey {
        case showsWritingPrompt
        case showsEntryCounts
        case startingTimeline
        case calendarAccess
        case noteBackground
        case pencilEnabled
        case updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        showsWritingPrompt = try container.decodeIfPresent(
            Bool.self,
            forKey: .showsWritingPrompt
        ) ?? true
        showsEntryCounts = try container.decodeIfPresent(
            Bool.self,
            forKey: .showsEntryCounts
        ) ?? true
        startingTimeline = try container.decodeIfPresent(
            StartingTimeline.self,
            forKey: .startingTimeline
        ) ?? .allEntries
        calendarAccess = try container.decodeIfPresent(
            CalendarAccessPreference.self,
            forKey: .calendarAccess
        ) ?? .writeOnly
        noteBackground = try container.decodeIfPresent(
            NoteBackgroundStyle.self,
            forKey: .noteBackground
        ) ?? .ruled
        pencilEnabled = try container.decodeIfPresent(
            Bool.self,
            forKey: .pencilEnabled
        ) ?? false
        updatedAt = try container.decodeIfPresent(
            Date.self,
            forKey: .updatedAt
        ) ?? .distantPast
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(showsWritingPrompt, forKey: .showsWritingPrompt)
        try container.encode(showsEntryCounts, forKey: .showsEntryCounts)
        try container.encode(startingTimeline, forKey: .startingTimeline)
        try container.encode(calendarAccess, forKey: .calendarAccess)
        try container.encode(noteBackground, forKey: .noteBackground)
        try container.encode(pencilEnabled, forKey: .pencilEnabled)
        try container.encode(updatedAt, forKey: .updatedAt)
    }
}