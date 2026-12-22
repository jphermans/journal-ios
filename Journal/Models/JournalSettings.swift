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

struct JournalSettings: Codable, Equatable {
    var showsWritingPrompt = true
    var showsEntryCounts = true
    var startingTimeline: StartingTimeline = .allEntries
    var calendarAccess: CalendarAccessPreference = .writeOnly
    var updatedAt = Date.distantPast
}