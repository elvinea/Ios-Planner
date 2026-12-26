import Foundation

enum Area: String, Codable, CaseIterable, Identifiable {
    case personal, work
    var id: String { rawValue }
    var name: String { self == .personal ? "Personal" : "Work" }
}

enum Column: Int, Codable, CaseIterable, Identifiable {
    case ideas, doing, testing, done
    var id: Int { rawValue }
    var name: String { ["Ideas", "Doing", "Testing", "Done"][rawValue] }
    var next: Column? { Column(rawValue: rawValue + 1) }
}

/// Something to do. Lives in one project and one column of the board.
struct Card: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var detail = ""
    var images: [String] = []
    var column: Column = .ideas
    var created = Date()
    var moved = Date()
}

struct Note: Identifiable, Codable, Equatable {
    var id = UUID()
    var text: String
    var images: [String] = []
    var pinned = false
    var created = Date()
}

struct Project: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var area: Area
    var icon = "star.fill"
    var tint: Tint = .blue
    var cards: [Card] = []
    var notes: [Note] = []
    var parked = false
    /// Set by "Not now" on Next up, which sends the project to the back of the queue.
    var snoozed: Date?
    var created = Date()

    /// The one thing to do next: newest in Doing, then Testing, then Ideas.
    var nextCard: Card? {
        for column in [Column.doing, .testing, .ideas] {
            if let card = cards.filter({ $0.column == column }).max(by: { $0.moved < $1.moved }) { return card }
        }
        return nil
    }
    var sortedNotes: [Note] {
        notes.sorted { ($0.pinned ? 1 : 0, $0.created) > ($1.pinned ? 1 : 0, $1.created) }
    }
    var openCards: [Card] {
        cards.filter { $0.column != .done }.sorted { ($0.column == .ideas ? -1 : $0.column.rawValue, $0.moved) > ($1.column == .ideas ? -1 : $1.column.rawValue, $1.moved) }
    }
    var doneCards: [Card] { cards.filter { $0.column == .done }.sorted { $0.moved > $1.moved } }
}

/// An idea saved with "Sort it later".
struct InboxItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var text: String
    var images: [String] = []
    var area: Area
    var created = Date()
}

struct Library: Codable, Equatable {
    var version = 1
    var projects: [Project] = []
    var inbox: [InboxItem] = []

    var allImages: Set<String> {
        var ids = Set(inbox.flatMap(\.images))
        for project in projects {
            ids.formUnion(project.cards.flatMap(\.images))
            ids.formUnion(project.notes.flatMap(\.images))
        }
        return ids
    }
}

/// One file holding everything, for moving to a new phone or keeping safe.
struct Backup: Codable {
    var library: Library
    var images: [String: Data]
}

struct BoardCard: Identifiable, Equatable {
    var project: Project
    var card: Card
    var id: UUID { card.id }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
