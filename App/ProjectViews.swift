import SwiftUI
import UniformTypeIdentifiers

struct ProjectsView: View {
    @Environment(Store.self) private var store
    @Binding var area: Area
    @Binding var openCard: BoardCard?
    var openProject: (UUID) -> Void
    @State private var adding = false
    @State private var reply = false
    @State private var filing: InboxItem?
    @State private var showParked = false
    @State private var sharing: Sharing?
    @State private var importing = false
    @State private var restoring: URL?
    @State private var message: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScreenTitle(text: "Projects") { AreaSwitch(area: $area) }
                HStack(spacing: 10) {
                    Button { adding = true } label: { Label("New project", systemImage: "plus") }.buttonStyle(Pill(look: .white)).accessibilityIdentifier("new-project")
                    Menu {
                        Button("Paste from Claude", systemImage: "doc.on.clipboard") { reply = true }
                        Button("Back up everything", systemImage: "square.and.arrow.up") {
                            do { sharing = Sharing(items: [try store.makeBackup()]) } catch { message = "The backup couldn't be made. Check your iPhone has free space." }
                        }
                        Button("Restore a backup", systemImage: "arrow.counterclockwise") { importing = true }
                    } label: {
                        Image(systemName: "ellipsis").font(.headline).foregroundStyle(Color.brandDark).frame(width: 50, height: 50).background(.white, in: .circle)
                    }.accessibilityLabel("More")
                }
                let inbox = store.inbox(area)
                if !inbox.isEmpty {
                    SectionTitle("Still to sort")
                    ForEach(inbox) { item in
                        VStack(alignment: .leading, spacing: 10) {
                            if !item.text.isEmpty { Text(item.text).font(.body) }
                            if !item.images.isEmpty { PictureRow(ids: item.images, size: 84) }
                            HStack {
                                Button("File it") { filing = item }.buttonStyle(Pill(look: .soft, height: 44, wide: false))
                                Spacer()
                                Button("Delete") { withAnimation { store.removeFromInbox(item.id) } }.buttonStyle(Pill(look: .danger, height: 44, wide: false))
                            }
                        }.bubble()
                    }
                    SectionTitle("Projects")
                }
                let projects = store.projects(in: area)
                ForEach(projects) { row($0) }
                if projects.isEmpty { EmptyBubble(icon: "folder.badge.plus", title: "No \(area.name.lowercased()) projects yet", text: "Make one, then add ideas, notes and screenshots to it.") }
                let parked = store.projects(in: area, parked: true)
                if !parked.isEmpty {
                    Button(showParked ? "Hide parked projects" : "Show parked projects (\(parked.count))") { withAnimation { showParked.toggle() } }
                        .buttonStyle(Pill(look: .white, height: 46))
                    if showParked { ForEach(parked) { row($0) } }
                }
            }
            .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
        .sheet(isPresented: $adding) { ProjectEditor(project: Project(name: "", area: area), isNew: true) { openProject($0) } }
        .sheet(isPresented: $reply) { ReplyView(project: nil, area: area) }
        .sheet(item: $filing) { CaptureView(area: area, inbox: $0) }
        .sheet(item: $sharing) { ShareSheet(items: $0.items) }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { if case .success(let url) = $0 { restoring = url } }
        .confirmationDialog("Replace everything in the app with this backup?", isPresented: Binding(get: { restoring != nil }, set: { if !$0 { restoring = nil } }),
                            titleVisibility: .visible, presenting: restoring) { url in
            Button("Replace everything", role: .destructive) {
                do { try store.restore(from: url); message = "Your backup is back." } catch { message = "That file isn't a Planner backup, so nothing was changed." }
            }
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) { Button("OK") {} }
    }

    private func row(_ project: Project) -> some View {
        Button { openProject(project.id) } label: {
            HStack(spacing: 12) {
                ProjectTile(project: project)
                VStack(alignment: .leading, spacing: 1) {
                    Text(project.name).font(.headline).multilineTextAlignment(.leading)
                    let tasks = project.openCards.count, notes = project.notes.count
                    Text("\(tasks) \(tasks == 1 ? "task" : "tasks"), \(notes) \(notes == 1 ? "note" : "notes")").font(.subheadline).foregroundStyle(Color.quiet)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.subheadline.weight(.bold)).foregroundStyle(Color.quiet)
            }.bubble(26, padding: 14)
        }.buttonStyle(.plain)
    }
}

struct ProjectEditor: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var project: Project
    var isNew = false
    var saved: (UUID) -> Void = { _ in }
    var deleted: () -> Void = {}
    @State private var deleting = false
    @FocusState private var typing: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        ProjectTile(project: project, size: 60)
                        TextField("Project name", text: $project.name).font(.title2.weight(.bold)).focused($typing).accessibilityIdentifier("project-name")
                    }.bubble()
                    HStack { SectionTitle("Area"); Spacer(); AreaSwitch(area: $project.area) }
                    SectionTitle("Colour")
                    HStack(spacing: 0) {
                        ForEach(Tint.allCases) { tint in
                            Button { project.tint = tint } label: {
                                Circle().fill(tint.soft).frame(width: 44, height: 44)
                                    .overlay { if tint == project.tint { Circle().stroke(tint.ink, lineWidth: 3); Image(systemName: "checkmark").font(.headline).foregroundStyle(tint.ink) } }
                            }.frame(maxWidth: .infinity).accessibilityLabel(tint.rawValue).accessibilityAddTraits(tint == project.tint ? .isSelected : [])
                        }
                    }.bubble(26, padding: 12)
                    SectionTitle("Icon")
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 48))], spacing: 8) {
                        ForEach(projectIcons, id: \.self) { icon in
                            let on = icon == project.icon
                            Button { project.icon = icon } label: {
                                Image(systemName: icon).font(.title3).frame(width: 46, height: 46)
                                    .foregroundStyle(on ? project.tint.ink : Color.quiet)
                                    .background(on ? project.tint.soft : .clear, in: .rect(cornerRadius: 15, style: .continuous))
                            }.accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }.bubble(26, padding: 12)
                    if !isNew {
                        Toggle(isOn: $project.parked) {
                            VStack(alignment: .leading) { Text("Parked").font(.headline); Text("Hides it from the board and Next up.").font(.subheadline).foregroundStyle(Color.quiet) }
                        }.tint(.good).bubble()
                        Button("Delete project") { deleting = true }.buttonStyle(Pill(look: .danger))
                    }
                }.padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.ground)
            .navigationTitle(isNew ? "New project" : "Edit project").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        project.name = project.name.trimmed
                        // Take only the settings, so nothing added meanwhile is lost.
                        if isNew { store.save(project) }
                        else { store.edit(project.id) { $0.name = project.name; $0.area = project.area; $0.icon = project.icon; $0.tint = project.tint; $0.parked = project.parked } }
                        dismiss()
                        saved(project.id)
                    }.disabled(project.name.trimmed.isEmpty)
                }
            }
            .confirmationDialog("Delete “\(project.name)” with all its tasks, notes and screenshots?", isPresented: $deleting, titleVisibility: .visible) {
                Button("Delete project", role: .destructive) { dismiss(); deleted(); store.delete(project: project.id) }
            }
        }
        .fontDesign(.rounded)
        .onAppear { if isNew { typing = true } }
    }
}

struct ProjectPage: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var id: UUID
    @Binding var openCard: BoardCard?
    @State private var newTask = ""
    @State private var draft = ""
    @State private var draftImages: [String] = []
    @State private var editing = false
    @State private var sending = false
    @State private var showDone = false
    @State private var editNote: Note?
    @FocusState private var focus: Field?
    enum Field { case task, note }

    var body: some View {
        if let project = store.project(id) { page(project) }
        else { Color.ground.ignoresSafeArea() }
    }

    private func page(_ project: Project) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Button { editing = true } label: {
                    HStack(spacing: 14) {
                        ProjectTile(project: project, size: 56)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(project.name).font(.title.weight(.heavy)).multilineTextAlignment(.leading)
                            Text(project.parked ? "\(project.area.name), parked" : project.area.name).font(.subheadline).foregroundStyle(Color.quiet)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "pencil").font(.headline).foregroundStyle(Color.brandDark).frame(width: 44, height: 44).background(.white, in: .circle)
                    }
                }.buttonStyle(.plain).accessibilityHint("Edit this project")

                VStack(alignment: .leading, spacing: 0) {
                    ForEach(project.openCards) { taskRow($0, project) }
                    HStack(spacing: 10) {
                        Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Color.brand)
                        TextField("Add a task", text: $newTask).font(.body).focused($focus, equals: .task).submitLabel(.done)
                            .accessibilityIdentifier("new-task")
                            .onSubmit {
                                guard !newTask.trimmed.isEmpty else { return }
                                withAnimation { store.add(Card(title: newTask.trimmed), to: id) }
                                newTask = ""
                                focus = .task
                            }
                    }.frame(minHeight: 46)
                    if !project.doneCards.isEmpty {
                        Button(showDone ? "Hide finished" : "Show finished (\(project.doneCards.count))") { withAnimation { showDone.toggle() } }
                            .font(.subheadline.weight(.bold)).foregroundStyle(Color.brandDark).frame(minHeight: 44)
                        if showDone { ForEach(project.doneCards) { taskRow($0, project) } }
                    }
                }.bubble(26, padding: 14)

                compose
                ForEach(project.sortedNotes) { noteBubble($0) }
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.ground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { sending = true } label: {
                    Label("Send to Claude", systemImage: "square.and.arrow.up").labelStyle(.titleAndIcon).font(.subheadline.weight(.bold)).foregroundStyle(.white)
                }.buttonStyle(.borderedProminent).buttonBorderShape(.capsule).accessibilityIdentifier("send")
            }
        }
        .sheet(isPresented: $editing) { ProjectEditor(project: project, deleted: { dismiss() }) }
        .sheet(isPresented: $sending) { SendToClaudeView(project: project) }
        .sheet(item: $editNote) { NoteSheet(note: $0, project: id) }
        .onDisappear { focus = nil }
    }

    private func taskRow(_ card: Card, _ project: Project) -> some View {
        let done = card.column == .done
        return HStack(spacing: 10) {
            Button { withAnimation(.spring) { store.move(card.id, to: done ? .doing : .done) } } label: {
                Image(systemName: done ? "checkmark.circle.fill" : "circle").font(.title2)
                    .foregroundStyle(done ? Color.good : .quiet).frame(width: 34, height: 44).contentShape(.rect)
            }.accessibilityLabel(done ? "Mark \(card.title) not finished" : "Finish \(card.title)")
            Button { openCard = BoardCard(project: project, card: card) } label: {
                HStack {
                    Text(card.title).font(done ? .body : .body.weight(.semibold)).strikethrough(done).foregroundStyle(done ? Color.quiet : .ink).multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    if !card.images.isEmpty { Label("\(card.images.count)", systemImage: "photo").font(.footnote).foregroundStyle(Color.quiet) }
                    if !done { Text(card.column.name).font(.footnote.weight(.bold)).foregroundStyle(Color.quiet) }
                }.frame(minHeight: 44).contentShape(.rect)
            }
        }.buttonStyle(.plain)
    }

    private var compose: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Write a note", text: $draft, axis: .vertical).lineLimit(1...10).font(.body).focused($focus, equals: .note)
                .frame(minHeight: 30).accessibilityIdentifier("new-note")
            if !draftImages.isEmpty { PictureRow(ids: draftImages, size: 96) { id in draftImages.removeAll { $0 == id } } }
            AddPictures(images: $draftImages, text: $draft)
            if !draft.trimmed.isEmpty || !draftImages.isEmpty {
                Button("Save note") {
                    withAnimation { store.add(Note(text: draft.trimmed, images: draftImages), to: id); draft = ""; draftImages = [] }
                    focus = nil
                }.buttonStyle(Pill())
            }
        }.bubble(30)
    }

    private func noteBubble(_ note: Note) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if !note.text.isEmpty { Text(note.text).font(.body).textSelection(.enabled) }
            if note.images.count == 1, let only = note.images.first { BigPicture(id: only) }
            else if !note.images.isEmpty { PictureRow(ids: note.images) }
            HStack(spacing: 8) {
                if note.pinned { Image(systemName: "pin.fill").foregroundStyle(Color.brand).accessibilityLabel("Pinned") }
                Text(note.created, format: .relative(presentation: .named)).font(.subheadline).foregroundStyle(Color.quiet).lineLimit(1)
                Spacer()
                Button("Make it a task") { withAnimation { store.makeTask(from: note, in: id) } }.buttonStyle(Pill(look: .soft, height: 44, wide: false))
                Menu {
                    Button("Edit", systemImage: "pencil") { editNote = note }
                    Button(note.pinned ? "Unpin" : "Pin to top", systemImage: "pin") { withAnimation { var n = note; n.pinned.toggle(); store.save(n, in: id) } }
                    Button("Copy text", systemImage: "doc.on.doc") { UIPasteboard.general.string = note.text }
                    Button("Delete", systemImage: "trash", role: .destructive) { withAnimation { store.delete(note: note.id, in: id) } }
                } label: { Image(systemName: "ellipsis").font(.headline).frame(width: 44, height: 44).foregroundStyle(Color.brandDark).background(Color.brandSoft, in: .circle) }
                    .accessibilityLabel("Note options")
            }
        }.bubble()
    }
}

struct BigPicture: View {
    var id: String
    @State private var open = false
    var body: some View {
        Button { open = true } label: {
            Color.clear.frame(height: 190).overlay { Thumb(id: id) }.clipShape(.rect(cornerRadius: 18, style: .continuous)).contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityLabel("Open screenshot")
        .fullScreenCover(isPresented: $open) { PictureViewer(ids: [id], current: id) }
    }
}

struct NoteSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var note: Note
    var project: UUID
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    TextField("Note", text: $note.text, axis: .vertical).font(.body).lineLimit(4...)
                    if !note.images.isEmpty { PictureRow(ids: note.images) { id in note.images.removeAll { $0 == id } } }
                    AddPictures(images: $note.images, text: $note.text)
                }.bubble(30).padding(20)
            }
            .background(Color.ground).navigationTitle("Edit note").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { store.save(note, in: project); dismiss() } }
            }
        }.fontDesign(.rounded).interactiveDismissDisabled()
    }
}

struct CardSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var card: Card
    @State private var project: UUID
    @State private var deleting = false
    private let start: BoardCard

    init(item: BoardCard) {
        start = item
        _card = State(initialValue: item.card)
        _project = State(initialValue: item.project.id)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        TextField("Task", text: $card.title, axis: .vertical).font(.title2.weight(.bold))
                        Divider()
                        TextField("Details", text: $card.detail, axis: .vertical).font(.body).lineLimit(3...)
                        if !card.images.isEmpty { PictureRow(ids: card.images) { id in card.images.removeAll { $0 == id } } }
                        AddPictures(images: $card.images, text: $card.detail)
                    }.bubble(30)
                    SectionTitle("Where it's up to")
                    HStack(spacing: 8) {
                        ForEach(Column.allCases) { column in
                            let on = column == card.column
                            Button { card.column = column } label: {
                                Text(column.name).font(.subheadline.weight(.bold)).lineLimit(1).minimumScaleFactor(0.8)
                                    .frame(maxWidth: .infinity, minHeight: 48)
                                    .foregroundStyle(on ? .white : Color.ink).background(on ? Color.brand : .white, in: .capsule)
                            }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    SectionTitle("Project")
                    ProjectChips(area: start.project.area, picked: Binding(get: { project }, set: { if let id = $0 { project = id } }))
                    Button("Delete task") { deleting = true }.buttonStyle(Pill(look: .danger))
                }.padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.ground).navigationTitle(start.project.name).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { card.title = card.title.trimmed; store.save(card, in: project); dismiss() }.disabled(card.title.trimmed.isEmpty)
                }
            }
            .confirmationDialog("Delete this task?", isPresented: $deleting, titleVisibility: .visible) {
                Button("Delete task", role: .destructive) { store.delete(card: card.id); dismiss() }
            }
        }
        .fontDesign(.rounded)
        .interactiveDismissDisabled(card != start.card)
    }
}
