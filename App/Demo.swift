#if DEBUG
import UIKit

/// Made-up projects for the automatic tests. Never part of the installed app.
@MainActor enum Demo {
    static func empty() -> Store {
        let folder = FileManager.default.temporaryDirectory.appending(path: "empty-\(UUID().uuidString)")
        UserDefaults.standard.removeObject(forKey: "area")
        return Store(folder: folder)
    }
    static func store() -> Store {
        let store = empty()
        func shot(_ colour: UIColor) -> String {
            let image = UIGraphicsImageRenderer(size: CGSize(width: 390, height: 300)).image { c in
                UIColor(white: 0.16, alpha: 1).setFill(); c.fill(CGRect(x: 0, y: 0, width: 390, height: 300))
                for i in 0..<5 {
                    colour.setFill(); UIBezierPath(roundedRect: CGRect(x: 24, y: 30 + i * 52, width: 36, height: 36), cornerRadius: 9).fill()
                    UIColor.lightGray.setFill(); UIBezierPath(roundedRect: CGRect(x: 76, y: 40 + i * 52, width: 150 + i * 20, height: 14), cornerRadius: 7).fill()
                }
            }
            return ImageStore.save(image) ?? ""
        }
        func ago(_ hours: Double) -> Date { Date(timeIntervalSinceNow: -hours * 3600) }
        store.save(Project(name: "Shop finder", area: .personal, icon: "tag.fill", tint: .orange, cards: [
            Card(title: "Build the list screen", detail: "Match the screenshot.", images: [shot(.systemOrange), shot(.systemPink)], column: .doing, moved: ago(1)),
            Card(title: "Pick a name", column: .ideas, moved: ago(20)),
            Card(title: "Read the price file", column: .done, moved: ago(40))], notes: [
            Note(text: "Put the filters down the side of this window, so they're always in reach.", images: [shot(.systemBlue)], created: ago(2)),
            Note(text: "Prices update once a day.", pinned: true, created: ago(30))]))
        store.save(Project(name: "Watch face", area: .personal, icon: "applewatch", tint: .pink, cards: [
            Card(title: "Design the first face", column: .doing, moved: ago(3)), Card(title: "Check it in sunlight", column: .testing, moved: ago(9))]))
        store.save(Project(name: "Garden shelf", area: .personal, icon: "hammer.fill", tint: .green, cards: [Card(title: "Measure the wall", column: .ideas, moved: ago(5))]))
        store.save(Project(name: "Old website", area: .personal, icon: "globe", tint: .teal, parked: true))
        store.save(Project(name: "Training course", area: .work, icon: "book.fill", tint: .blue, cards: [
            Card(title: "Write part one", detail: "Four exercises", column: .doing, moved: ago(1)), Card(title: "Record the video", column: .ideas, moved: ago(4))]))
        store.save(Project(name: "Quote template", area: .work, icon: "doc.text.fill", tint: .purple, cards: [Card(title: "Check the totals", column: .testing, moved: ago(2))]))
        store.addToInbox(InboxItem(text: "Longer straps for the camera bag", area: .personal))
        return store
    }
}
#endif
