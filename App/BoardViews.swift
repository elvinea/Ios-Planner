import SwiftUI

struct BoardView: View {
    @Environment(Store.self) private var store
    @Binding var area: Area
    @Binding var openCard: BoardCard?
    var openProject: (UUID) -> Void
    @State private var column = Column.doing
    @State private var searching = false

    var body: some View {
        VStack(spacing: 14) {
            ScreenTitle(text: "Board") {
                Button { searching = true } label: {
                    Image(systemName: "magnifyingglass").font(.headline).foregroundStyle(Color.ink).frame(width: 46, height: 46).background(.white, in: .circle)
                }.accessibilityLabel("Search")
                AreaSwitch(area: $area)
            }.padding(.horizontal, 20)
            HStack(spacing: 8) {
                ForEach(Column.allCases) { item in
                    let on = item == column
                    Button { withAnimation(.spring(duration: 0.35, bounce: 0.2)) { column = item } } label: {
                        VStack(spacing: 0) {
                            Text("\(store.board(area, item).count)").font(.title3.weight(.heavy))
                            Text(item.name).font(.footnote.weight(.bold)).lineLimit(1).minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity, minHeight: 64)
                        .foregroundStyle(on ? .white : Color.ink)
                        .background(on ? Color.brand : .white, in: .rect(cornerRadius: 22, style: .continuous))
                        .shadow(color: Color(hex: 0x283250).opacity(0.07), radius: 9, y: 5)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .accessibilityIdentifier("column-\(item.name)")
                }
            }.padding(.horizontal, 20)
            TabView(selection: $column) {
                ForEach(Column.allCases) { item in list(item).tag(item) }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .padding(.top, 10)
        .sheet(isPresented: $searching) {
            SearchView(area: area, openCard: { openCard = $0 }, openProject: openProject)
        }
    }

    private func list(_ column: Column) -> some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                let cards = store.board(area, column)
                ForEach(cards) { item in
                    BoardCardRow(item: item, openProject: openProject) { openCard = item }
                }
                if cards.isEmpty {
                    EmptyBubble(icon: column == .done ? "checkmark" : "tray", title: "Nothing in \(column.name)",
                                text: column == .ideas ? "Tap the plus to add your first idea." : "Cards you move here will show up.")
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 6)
        }
        .scrollIndicators(.hidden)
    }
}

struct BoardCardRow: View {
    @Environment(Store.self) private var store
    var item: BoardCard
    var openProject: (UUID) -> Void
    var open: () -> Void
    @State private var deleting = false

    private var summary: String {
        let pictures = item.card.images.count
        if pictures > 0 { return pictures == 1 ? "1 screenshot" : "\(pictures) screenshots" }
        return item.card.detail.trimmed.components(separatedBy: .newlines).first ?? ""
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(action: open) {
                HStack(spacing: 12) {
                    ProjectTile(project: item.project)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.card.title).font(.headline).multilineTextAlignment(.leading)
                        Text(item.project.name).font(.subheadline).foregroundStyle(Color.quiet)
                    }
                    Spacer(minLength: 0)
                }.contentShape(.rect)
            }.buttonStyle(.plain)
            HStack {
                Text(summary).font(.subheadline).foregroundStyle(Color.quiet).lineLimit(1)
                Spacer()
                if let next = item.card.column.next {
                    Button { withAnimation(.spring(duration: 0.35)) { store.move(item.id, to: next) } } label: {
                        HStack(spacing: 5) { Text(next.name); Image(systemName: "arrow.right") }.font(.subheadline.weight(.bold))
                            .padding(.horizontal, 15).frame(minHeight: 44)
                            .foregroundStyle(Color.brandDark).background(Color.brandSoft, in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Move \(item.card.title) to \(next.name)")
                }
            }
        }
        .bubble()
        .contentShape(.contextMenuPreview, .rect(cornerRadius: 26, style: .continuous))
        .contextMenu {
            ForEach(Column.allCases.filter { $0 != item.card.column }) { column in
                Button("Move to \(column.name)") { withAnimation { store.move(item.id, to: column) } }
            }
            Button("Open project", systemImage: "folder") { openProject(item.project.id) }
            Button("Delete", systemImage: "trash", role: .destructive) { deleting = true }
        }
        .confirmationDialog("Delete “\(item.card.title)”?", isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { withAnimation { store.delete(card: item.id) } }
        }
    }
}

/// The whole board at once, for a phone on its side on the desk. Cards drag between columns.
struct DeskBoard: View {
    @Environment(Store.self) private var store
    @Binding var area: Area
    @Binding var openCard: BoardCard?
    var add: () -> Void
    @State private var over: Column?

    private func colour(_ column: Column) -> Color {
        [Color(hex: 0xE3E5EE), Color(hex: 0xD3E6FC), Color(hex: 0xFFEFC4), Color(hex: 0xD6F2E0)][column.rawValue]
    }

    var body: some View {
        VStack(spacing: 10) {
            ScreenTitle(text: "Board") {
                AreaSwitch(area: $area)
                Button { add() } label: { Label("Add", systemImage: "plus") }.buttonStyle(Pill(height: 48, wide: false))
            }
            HStack(alignment: .top, spacing: 10) {
                ForEach(Column.allCases) { column in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(column.name).font(.headline).padding(.leading, 6).accessibilityAddTraits(.isHeader)
                        ScrollView {
                            LazyVStack(spacing: 8) {
                                ForEach(store.board(area, column)) { item in
                                    Button { openCard = item } label: {
                                        HStack(spacing: 8) {
                                            ProjectTile(project: item.project, size: 32)
                                            VStack(alignment: .leading, spacing: 0) {
                                                Text(item.card.title).font(.subheadline.weight(.bold)).lineLimit(2).multilineTextAlignment(.leading)
                                                Text(item.project.name).font(.caption).foregroundStyle(Color.quiet).lineLimit(1)
                                            }
                                            Spacer(minLength: 0)
                                        }
                                        .padding(8).background(.white, in: .rect(cornerRadius: 18, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                    .draggable(item.id.uuidString)
                                }
                            }
                        }.scrollIndicators(.hidden)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(colour(column), in: .rect(cornerRadius: 26, style: .continuous))
                    .overlay { if over == column { RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(Color.brand, lineWidth: 3) } }
                    .dropDestination(for: String.self) { ids, _ in
                        withAnimation { for id in ids.compactMap(UUID.init) { store.move(id, to: column) } }
                        return true
                    } isTargeted: { on in if on { over = column } else if over == column { over = nil } }
                }
            }
        }
        .padding(.horizontal, 8).padding(.top, 10).padding(.bottom, 2)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}

struct SearchView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var area: Area
    var openCard: (BoardCard) -> Void
    var openProject: (UUID) -> Void
    @State private var text = ""
    @FocusState private var typing: Bool

    /// The sheet has to be gone before the next screen can open.
    private func leave(_ then: @escaping () -> Void) {
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: then)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    TextField("Search \(area.name.lowercased()) projects", text: $text).font(.title3).focused($typing).bubble(24)
                    let cards = text.trimmed.isEmpty ? [] : store.search(text.trimmed, in: area)
                    let notes = text.trimmed.isEmpty ? [] : store.searchNotes(text.trimmed, in: area)
                    ForEach(cards) { item in
                        row(item.project, item.card.title, "\(item.project.name), \(item.card.column.name)") { leave { openCard(item) } }
                    }
                    ForEach(notes, id: \.note.id) { hit in
                        row(hit.project, hit.note.text, "Note in \(hit.project.name)") { leave { openProject(hit.project.id) } }
                    }
                    if !text.trimmed.isEmpty && cards.isEmpty && notes.isEmpty {
                        EmptyBubble(icon: "magnifyingglass", title: "No matches", text: "Try fewer words, or switch between Personal and Work.")
                    }
                }.padding(20)
            }
            .background(Color.ground).navigationTitle("Search").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
        .fontDesign(.rounded)
        .onAppear { typing = true }
    }

    private func row(_ project: Project, _ title: String, _ sub: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ProjectTile(project: project, size: 42)
                VStack(alignment: .leading) {
                    Text(title).font(.headline).lineLimit(2).multilineTextAlignment(.leading)
                    Text(sub).font(.subheadline).foregroundStyle(Color.quiet)
                }
            }.bubble(24, padding: 14)
        }.buttonStyle(.plain)
    }
}
