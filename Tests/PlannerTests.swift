import XCTest
@testable import Planner

@MainActor final class PlannerTests: XCTestCase {
    private var folder: URL!
    override func setUp() async throws { folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString) }

    private func picture() -> String {
        ImageStore.save(UIGraphicsImageRenderer(size: CGSize(width: 60, height: 40)).image { UIColor.red.setFill(); $0.fill(CGRect(x: 0, y: 0, width: 60, height: 40)) })!
    }

    func testSavesAndLoadsAgain() {
        let a = Store(folder: folder)
        let id = picture(), p = Project(name: "One", area: .work, cards: [Card(title: "T", images: [id])])
        a.save(p)
        let stray = picture()
        let b = Store(folder: folder)
        XCTAssertEqual(a.library, b.library)
        XCTAssertNotNil(ImageStore.full(id))
        XCTAssertNil(ImageStore.full(stray))
    }

    func testDamagedFileIsKeptAndLastCopyUsed() throws {
        Store(folder: folder).save(Project(name: "One", area: .personal))
        _ = Store(folder: folder)
        try Data("nope".utf8).write(to: folder.appending(path: "planner.json"))
        let store = Store(folder: folder)
        XCTAssertEqual(store.library.projects.map(\.name), ["One"])
        XCTAssertNotNil(store.problem)
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: folder.path).contains { $0.hasPrefix("planner-unreadable") })
    }

    func testAreasStayApartAndParkedIsHidden() {
        let s = Store(folder: folder)
        s.save(Project(name: "Home", area: .personal, cards: [Card(title: "h")]))
        s.save(Project(name: "Job", area: .work, cards: [Card(title: "w")]))
        s.save(Project(name: "Later", area: .work, cards: [Card(title: "x")], parked: true))
        XCTAssertEqual(s.board(.personal, .ideas).map(\.card.title), ["h"])
        XCTAssertEqual(s.board(.work, .ideas).map(\.card.title), ["w"])
        XCTAssertEqual(s.nextUp(.work).count, 1)
    }

    func testMoveNotNowAndChangeProject() {
        let s = Store(folder: folder)
        let a = Card(title: "a", column: .doing), b = Card(title: "b")
        let p = Project(name: "P", area: .personal, cards: [a]), q = Project(name: "Q", area: .personal, cards: [b])
        s.save(p); s.save(q)
        XCTAssertEqual(s.nextUp(.personal).map(\.card.title), ["a", "b"])
        s.edit(p.id) { $0.snoozed = Date() }
        XCTAssertEqual(s.nextUp(.personal).map(\.card.title), ["b", "a"])
        s.move(b.id, to: .testing)
        XCTAssertEqual(s.board(.personal, .testing).map(\.id), [b.id])
        s.save(a, in: q.id)
        XCTAssertEqual(s.project(p.id)?.cards.count, 0)
        XCTAssertEqual(s.project(q.id)?.cards.count, 2)
        s.save(a, in: UUID())
        XCTAssertEqual(s.project(q.id)?.cards.count, 2)
    }

    func testExportNumbersScreenshotsInOrder() {
        let p = Project(name: "P", area: .personal, cards: [Card(title: "Task", images: ["a", "b"], column: .doing), Card(title: "Old", images: ["z"], column: .done)],
                        notes: [Note(text: "Look", images: ["c"])])
        var e = ClaudeExport()
        e.ask = "Fix it"
        let out = e.build(p)
        XCTAssertEqual(out.images, ["a", "b", "c"])
        XCTAssertTrue(out.text.contains("- [Doing] Task (screenshot 1, 2)"))
        XCTAssertTrue(out.text.contains("- Look (screenshot 3)"))
        XCTAssertTrue(out.text.contains("What I want done: Fix it"))
        XCTAssertFalse(out.text.contains("Old"))
        e.screenshots = false
        XCTAssertEqual(e.build(p).images, [])
        XCTAssertEqual(e.imageCount(p), 3)
    }

    func testReadsAReply() {
        let reply = """
        Sure! Note: this line is chat, not an item.
        ```
        TASK (Doing): Add the window
        - **TASK (Testing):** Check it: twice
        TASK: No column given
        DONE: old one
        NOTE: Uses https://example.com
        ```
        """
        let items = PlannerUpdate(reply).items
        XCTAssertEqual(items.map(\.text), ["Add the window", "Check it: twice", "No column given", "old one", "Uses https://example.com"])
        XCTAssertEqual(items.map(\.kind), [.task(.doing), .task(.testing), .task(.ideas), .done, .note])
        let s = Store(folder: folder), p = Project(name: "P", area: .personal, cards: [Card(title: "Old one")])
        s.save(p)
        s.apply(items, to: p.id, area: .personal)
        XCTAssertEqual(s.board(.personal, .done).map(\.card.title), ["Old one"])
        XCTAssertEqual(s.project(p.id)?.cards.count, 4)
        XCTAssertEqual(s.project(p.id)?.notes.count, 1)
    }

    func testReplyCanMakeProjects() {
        let s = Store(folder: folder)
        s.save(Project(name: "Here", area: .personal))
        s.apply(PlannerUpdate("PROJECT (Work): New one\nTASK (Doing): A\nPROJECT (Personal): here\nTASK: B").items, to: nil, area: .personal)
        XCTAssertEqual(s.library.projects.count, 2)
        XCTAssertEqual(s.board(.work, .doing).map(\.card.title), ["A"])
        XCTAssertEqual(s.board(.personal, .ideas).map(\.card.title), ["B"])
    }

    func testOurOwnGuideIsReadable() {
        XCTAssertEqual(PlannerUpdate(ClaudeExport.replyGuide).items.count, 5)
    }

    func testBackupAndRestore() throws {
        let a = Store(folder: folder)
        let id = picture()
        a.save(Project(name: "One", area: .work, notes: [Note(text: "n", images: [id])]))
        let file = try a.makeBackup(), before = a.library
        let b = Store(folder: folder.appending(path: "second"))
        XCTAssertNil(ImageStore.full(id))
        try b.restore(from: file)
        XCTAssertEqual(b.library, before)
        XCTAssertNotNil(ImageStore.full(id))
        XCTAssertThrowsError(try b.restore(from: folder.appending(path: "planner.json")))
    }

    func testPDFHasEveryPage() throws {
        _ = Store(folder: folder)
        let url = try ClaudeExport.pdf(name: "A/B", text: String(repeating: "line of text\n", count: 200), images: [picture(), picture()])
        let doc = try XCTUnwrap(CGPDFDocument(url as CFURL))
        XCTAssertGreaterThanOrEqual(doc.numberOfPages, 5)
    }
}
