import UIKit
import CoreText

/// What goes to Claude from one project.
struct ClaudeExport {
    var tasks = true, notes = true, screenshots = true, finished = false
    var ask = ""

    static let replyGuide = """
    When you reply, finish with an update I can paste back into my planner app. Put it in one code block, one item per line, using only these line types:
    TASK (Ideas): something to do later
    TASK (Doing): something to do now
    TASK (Testing): something to check
    DONE: the exact title of a task above that is now finished
    NOTE: something worth remembering
    """

    /// The message, and the pictures it mentions, numbered in the same order.
    func build(_ project: Project) -> (text: String, images: [String]) {
        var images: [String] = []
        func refs(_ ids: [String]) -> String {
            guard screenshots, !ids.isEmpty else { return "" }
            let numbers = ids.map { id -> String in images.append(id); return String(images.count) }
            return " (screenshot \(numbers.joined(separator: ", ")))"
        }
        func line(_ card: Card) -> String {
            let detail = card.detail.trimmed.isEmpty ? "" : "\n  " + card.detail.trimmed.replacingOccurrences(of: "\n", with: "\n  ")
            return "- [\(card.column.name)] \(card.title)\(refs(card.images))\(detail)"
        }
        var parts = ["# \(project.name)"]
        if !ask.trimmed.isEmpty { parts.append("What I want done: \(ask.trimmed)") }
        if tasks, !project.openCards.isEmpty { parts.append("## Tasks\n" + project.openCards.map(line).joined(separator: "\n")) }
        if finished, !project.doneCards.isEmpty { parts.append("## Finished\n" + project.doneCards.map(line).joined(separator: "\n")) }
        if notes, !project.notes.isEmpty {
            parts.append("## Notes\n" + project.sortedNotes.map { note in
                let text = note.text.trimmed.isEmpty ? "Screenshot" : note.text.trimmed.replacingOccurrences(of: "\n", with: "\n  ")
                return "- \(text)\(refs(note.images))"
            }.joined(separator: "\n"))
        }
        parts.append("---\n" + Self.replyGuide)
        return (parts.joined(separator: "\n\n"), images)
    }

    func imageCount(_ project: Project) -> Int {
        var on = self
        on.screenshots = true
        return on.build(project).images.count
    }

    /// Copies pictures out with friendly names, ready for the share sheet.
    static func files(for ids: [String]) -> [URL] {
        let folder = FileManager.default.temporaryDirectory.appending(path: "Send")
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return ids.enumerated().compactMap { i, id in
            let to = folder.appending(path: "Screenshot \(i + 1).jpg")
            return (try? FileManager.default.copyItem(at: ImageStore.url(id), to: to)) == nil ? nil : to
        }
    }

    /// Everything in one PDF: the text, then one picture a page.
    static func pdf(name: String, text: String, images: [String]) throws -> URL {
        let page = CGRect(x: 0, y: 0, width: 595, height: 842), box = page.insetBy(dx: 48, dy: 48)
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 3
        let body = NSAttributedString(string: text, attributes: [.font: UIFont.systemFont(ofSize: 12), .paragraphStyle: style, .foregroundColor: UIColor.black])
        let setter = CTFramesetterCreateWithAttributedString(body)
        let data = UIGraphicsPDFRenderer(bounds: page).pdfData { context in
            var start = 0
            while start < body.length {
                context.beginPage()
                let cg = context.cgContext
                cg.textMatrix = .identity
                cg.translateBy(x: 0, y: page.height)
                cg.scaleBy(x: 1, y: -1)
                let frame = CTFramesetterCreateFrame(setter, CFRange(location: start, length: 0), CGPath(rect: box, transform: nil), nil)
                CTFrameDraw(frame, cg)
                let drawn = CTFrameGetVisibleStringRange(frame).length
                if drawn == 0 { break }
                start += drawn
            }
            for (i, id) in images.enumerated() {
                guard let image = ImageStore.full(id) else { continue }
                context.beginPage()
                ("Screenshot \(i + 1)" as NSString).draw(at: box.origin, withAttributes: [.font: UIFont.boldSystemFont(ofSize: 14)])
                let room = CGRect(x: box.minX, y: box.minY + 28, width: box.width, height: box.height - 28)
                let k = min(room.width / image.size.width, room.height / image.size.height, 1)
                image.draw(in: CGRect(x: room.minX, y: room.minY, width: image.size.width * k, height: image.size.height * k))
            }
        }
        let safe = name.components(separatedBy: CharacterSet(charactersIn: "/\\:?*|\"<>")).joined(separator: " ")
        let url = FileManager.default.temporaryDirectory.appending(path: "\(safe).pdf")
        try data.write(to: url, options: .atomic)
        return url
    }
}

/// Reads the TASK / DONE / NOTE / PROJECT lines out of a reply and ignores everything else.
struct PlannerUpdate {
    enum Kind: Equatable { case project, task(Column), done, note }
    struct Item: Identifiable, Equatable {
        var id = UUID()
        var kind: Kind
        var text: String
        var project: String?
        var area: Area?
    }
    var items: [Item] = []

    init(_ reply: String) {
        var project: String?, area: Area?
        for raw in reply.components(separatedBy: .newlines) {
            let line = raw.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "`", with: "")
                .drop { " \t-*•>#".contains($0) }
            guard let colon = line.firstIndex(of: ":") else { continue }
            let head = String(line[..<colon]).trimmed, text = String(line[line.index(after: colon)...]).trimmed
            guard !text.isEmpty else { continue }
            var word = head, option = ""
            if let open = head.firstIndex(of: "("), head.hasSuffix(")") {
                word = String(head[..<open]).trimmed
                option = String(head[head.index(after: open)...].dropLast()).trimmed.lowercased()
            }
            switch word {
            case "PROJECT":
                project = text
                area = Area(rawValue: option)
                items.append(Item(kind: .project, text: text, project: project, area: area))
            case "TASK":
                let column = Column.allCases.first { $0.name.lowercased() == option } ?? .ideas
                items.append(Item(kind: .task(column), text: text, project: project, area: area))
            case "DONE": items.append(Item(kind: .done, text: text, project: project, area: area))
            case "NOTE": items.append(Item(kind: .note, text: text, project: project, area: area))
            default: continue
            }
        }
    }
}
