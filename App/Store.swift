import Foundation
import Observation

@MainActor @Observable
final class Store {
    private(set) var library = Library()
    /// Shown to the user when loading or saving goes wrong.
    var problem: String?

    @ObservationIgnored private let file: URL
    @ObservationIgnored private let previous: URL

    init(folder: URL = .documentsDirectory) {
        file = folder.appending(path: "planner.json")
        previous = folder.appending(path: "planner-previous.json")
        ImageStore.folder = folder.appending(path: "Images")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        load()
    }

    // MARK: Loading and saving

    private func load() {
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        if let lib = Self.read(file) {
            library = lib
            // Keep yesterday's good copy, and clear out pictures nothing uses any more.
            try? Data(contentsOf: file).write(to: previous, options: .atomic)
            ImageStore.removeAll(except: lib.allImages)
            return
        }
        // Never overwrite a file that could not be read: put it aside first.
        let aside = file.deletingLastPathComponent().appending(path: "planner-unreadable-\(Int(Date().timeIntervalSince1970)).json")
        try? FileManager.default.moveItem(at: file, to: aside)
        if let lib = Self.read(previous) {
            library = lib
            problem = "Your board couldn't be opened, so this is the copy from the last time the app started. The damaged file is still in the Files app, under Planner."
        } else {
            problem = "Your board couldn't be opened. The damaged file is still in the Files app, under Planner."
        }
    }

    private static func read(_ url: URL) -> Library? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Library.self, from: data)
    }

    private func change(_ edit: (inout Library) -> Void) {
        edit(&library)
        do { try JSONEncoder().encode(library).write(to: file, options: .atomic) }
        catch { problem = "That change couldn't be saved. Check your iPhone has free space." }
    }

    // MARK: Looking things up

    func project(_ id: UUID?) -> Project? { library.projects.first { $0.id == id } }

    func projects(in area: Area, parked: Bool = false) -> [Project] {
        library.projects.filter { $0.area == area && $0.parked == parked }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func board(_ area: Area, _ column: Column) -> [BoardCard] {
        library.projects.filter { $0.area == area && !$0.parked }
            .flatMap { p in p.cards.filter { $0.column == column }.map { BoardCard(project: p, card: $0) } }
            .sorted { $0.card.moved > $1.card.moved }
    }

    func boardCard(_ id: UUID) -> BoardCard? {
        for p in library.projects { if let c = p.cards.first(where: { $0.id == id }) { return BoardCard(project: p, card: c) } }
        return nil
    }

    /// One step for each project. Snoozed projects go last, then Doing comes before Testing and Ideas.
    func nextUp(_ area: Area) -> [BoardCard] {
        func rank(_ c: Column) -> Int { c == .doing ? 0 : c == .testing ? 1 : 2 }
        return projects(in: area)
            .compactMap { p in p.nextCard.map { BoardCard(project: p, card: $0) } }
            .sorted { a, b in
                let sa = a.project.snoozed ?? .distantPast, sb = b.project.snoozed ?? .distantPast
                if sa != sb { return sa < sb }
                let ra = rank(a.card.column), rb = rank(b.card.column)
                return ra != rb ? ra < rb : a.card.moved > b.card.moved
            }
    }

    func inbox(_ area: Area) -> [InboxItem] {
        library.inbox.filter { $0.area == area }.sorted { $0.created > $1.created }
    }

    func search(_ text: String, in area: Area) -> [BoardCard] {
        library.projects.filter { $0.area == area }.flatMap { p in
            p.cards.filter { "\($0.title) \($0.detail) \(p.name)".localizedCaseInsensitiveContains(text) }
                .map { BoardCard(project: p, card: $0) }
        }
    }

    func searchNotes(_ text: String, in area: Area) -> [(project: Project, note: Note)] {
        library.projects.filter { $0.area == area }.flatMap { p in
            p.notes.filter { $0.text.localizedCaseInsensitiveContains(text) }.map { (p, $0) }
        }
    }

    // MARK: Projects

    func save(_ project: Project) {
        change { lib in
            if let i = lib.projects.firstIndex(where: { $0.id == project.id }) { lib.projects[i] = project }
            else { lib.projects.append(project) }
        }
    }
    func edit(_ id: UUID, _ edit: (inout Project) -> Void) {
        change { lib in
            guard let i = lib.projects.firstIndex(where: { $0.id == id }) else { return }
            edit(&lib.projects[i])
        }
    }
    func delete(project id: UUID) { change { $0.projects.removeAll { $0.id == id } } }

    // MARK: Cards

    func add(_ card: Card, to project: UUID) { edit(project) { $0.cards.append(card) } }

    func move(_ id: UUID, to column: Column) {
        guard let found = boardCard(id), found.card.column != column else { return }
        edit(found.project.id) { p in
            guard let i = p.cards.firstIndex(where: { $0.id == id }) else { return }
            p.cards[i].column = column
            p.cards[i].moved = Date()
            p.snoozed = nil
        }
    }

    /// Saves an edited card, moving it to another project when asked.
    func save(_ card: Card, in project: UUID) {
        change { lib in
            var card = card
            for i in lib.projects.indices {
                if let j = lib.projects[i].cards.firstIndex(where: { $0.id == card.id }) {
                    if lib.projects[i].cards[j].column != card.column { card.moved = Date() }
                    if lib.projects[i].id == project { lib.projects[i].cards[j] = card; return }
                    guard lib.projects.contains(where: { $0.id == project }) else { return }
                    lib.projects[i].cards.remove(at: j)
                    break
                }
            }
            if let i = lib.projects.firstIndex(where: { $0.id == project }) { lib.projects[i].cards.append(card) }
        }
    }
    func delete(card id: UUID) {
        change { lib in for i in lib.projects.indices { lib.projects[i].cards.removeAll { $0.id == id } } }
    }

    // MARK: Notes

    func add(_ note: Note, to project: UUID) { edit(project) { $0.notes.append(note) } }
    func save(_ note: Note, in project: UUID) {
        edit(project) { p in if let i = p.notes.firstIndex(where: { $0.id == note.id }) { p.notes[i] = note } }
    }
    func delete(note id: UUID, in project: UUID) { edit(project) { $0.notes.removeAll { $0.id == id } } }
    func makeTask(from note: Note, in project: UUID) {
        edit(project) { p in
            p.notes.removeAll { $0.id == note.id }
            p.cards.append(Self.card(text: note.text, images: note.images))
        }
    }

    /// First line becomes the title, the rest the details.
    static func card(text: String, images: [String], column: Column = .ideas) -> Card {
        let lines = text.trimmed.split(separator: "\n", maxSplits: 1).map { String($0).trimmed }
        return Card(title: lines.first ?? "Screenshot", detail: lines.count > 1 ? lines[1] : "", images: images, column: column)
    }

    // MARK: Inbox

    func addToInbox(_ item: InboxItem) { change { $0.inbox.append(item) } }
    func removeFromInbox(_ id: UUID) { change { $0.inbox.removeAll { $0.id == id } } }

    // MARK: Replies from Claude

    /// Adds what was picked from a reply. Lines after "PROJECT:" go to that project, made if it's new.
    func apply(_ items: [PlannerUpdate.Item], to project: UUID?, area: Area) {
        change { lib in
            var target = lib.projects.firstIndex { $0.id == project }
            var named: String?
            for item in items {
                if let name = item.project, name != named {
                    named = name
                    let itemArea = item.area ?? area
                    if let i = lib.projects.firstIndex(where: { $0.area == itemArea && $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
                        target = i
                    } else {
                        let tint = Tint.allCases[lib.projects.count % Tint.allCases.count]
                        lib.projects.append(Project(name: name, area: itemArea, tint: tint))
                        target = lib.projects.count - 1
                    }
                }
                guard let t = target else { continue }
                switch item.kind {
                case .project: break
                case .task(let column): lib.projects[t].cards.append(Card(title: item.text, column: column))
                case .note: lib.projects[t].notes.append(Note(text: item.text))
                case .done:
                    if let i = lib.projects[t].cards.firstIndex(where: { $0.title.caseInsensitiveCompare(item.text) == .orderedSame }) {
                        lib.projects[t].cards[i].column = .done
                        lib.projects[t].cards[i].moved = Date()
                    }
                }
            }
        }
    }

    // MARK: Backup

    func makeBackup() throws -> URL {
        var images: [String: Data] = [:]
        for id in library.allImages { if let data = try? Data(contentsOf: ImageStore.url(id)) { images[id] = data } }
        let data = try JSONEncoder().encode(Backup(library: library, images: images))
        let day = Date().formatted(.iso8601.year().month().day())
        let url = FileManager.default.temporaryDirectory.appending(path: "Planner backup \(day).json")
        try data.write(to: url, options: .atomic)
        return url
    }

    func restore(from url: URL) throws {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let backup = try JSONDecoder().decode(Backup.self, from: Data(contentsOf: url))
        try FileManager.default.createDirectory(at: ImageStore.folder, withIntermediateDirectories: true)
        for (id, data) in backup.images where !id.contains("/") && !id.hasPrefix(".") {
            try data.write(to: ImageStore.url(id), options: .atomic)
        }
        change { $0 = backup.library }
    }
}
