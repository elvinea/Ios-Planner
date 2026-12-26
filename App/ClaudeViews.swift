import SwiftUI

struct SendToClaudeView: View {
    @Environment(\.dismiss) private var dismiss
    var project: Project
    @State private var export = ClaudeExport()
    @State private var sharing: Sharing?
    @State private var reply = false
    @State private var copied = false
    @State private var failed = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) { ProjectTile(project: project); Text(project.name).font(.title3.weight(.bold)) }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("What do you want done?").font(.subheadline.weight(.bold)).foregroundStyle(Color.quiet)
                        TextField("Such as: build the next bit", text: $export.ask, axis: .vertical).font(.body).lineLimit(2...8).accessibilityIdentifier("ask")
                    }.bubble()
                    VStack(spacing: 0) {
                        row("Tasks", project.openCards.count, $export.tasks)
                        Divider()
                        row("Notes", project.notes.count, $export.notes)
                        Divider()
                        row("Finished tasks", project.doneCards.count, $export.finished)
                        Divider()
                        row("Screenshots", export.imageCount(project), $export.screenshots)
                    }.bubble(26, padding: 14)
                    Button {
                        let built = export.build(project)
                        let files: [Any] = ClaudeExport.files(for: built.images)
                        sharing = Sharing(items: [built.text] + files)
                    } label: { Label("Send to Claude", systemImage: "square.and.arrow.up") }.buttonStyle(Pill(height: 56)).accessibilityIdentifier("send-now")
                    HStack(spacing: 10) {
                        Button {
                            let built = export.build(project)
                            do { sharing = Sharing(items: [try ClaudeExport.pdf(name: project.name, text: built.text, images: built.images)]) } catch { failed = true }
                        } label: { Label("Send as PDF", systemImage: "doc.richtext") }.buttonStyle(Pill(look: .white))
                        Button {
                            UIPasteboard.general.string = export.build(project).text
                            withAnimation { copied = true }
                        } label: { Label(copied ? "Copied" : "Copy text", systemImage: copied ? "checkmark" : "doc.on.doc") }.buttonStyle(Pill(look: .white))
                    }
                    Text("Pick Claude in the list that opens. If some screenshots don't arrive, use the PDF: it holds everything in one file.")
                        .font(.footnote).foregroundStyle(Color.quiet)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Got a reply?").font(.headline)
                        Text("Copy it, and the new tasks and notes go onto your board.").font(.callout).foregroundStyle(Color(hex: 0x3F3557))
                        Button { reply = true } label: { Label("Add the reply", systemImage: "doc.on.clipboard") }.buttonStyle(Pill(look: .white, height: 48)).accessibilityIdentifier("add-reply")
                    }
                    .padding(18).background(Color(hex: 0xE7DDFF), in: .rect(cornerRadius: 28, style: .continuous))
                }.padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.ground).navigationTitle("Send to Claude").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .sheet(item: $sharing) { ShareSheet(items: $0.items) }
            .sheet(isPresented: $reply) { ReplyView(project: project, area: project.area) }
            .alert("The PDF couldn't be made", isPresented: $failed) { Button("OK") {} } message: { Text("Check your iPhone has free space, or send it the other way.") }
        }.fontDesign(.rounded)
    }

    private func row(_ name: String, _ count: Int, _ on: Binding<Bool>) -> some View {
        Toggle(isOn: on) { HStack(spacing: 6) { Text(name).font(.body.weight(.semibold)); Text("\(count)").foregroundStyle(Color.quiet) } }
            .tint(.good).frame(minHeight: 48)
    }
}

struct ReplyView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var project: Project?
    var area: Area
    @State private var text = ""
    @State private var off: Set<Int> = []

    var body: some View {
        // Items get new ids on every read, so rows go by position.
        let items = PlannerUpdate(text).items
        let usable = items.indices.filter { project != nil || items[$0].project != nil }
        let chosen = usable.filter { !off.contains($0) }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 12) {
                        TextField("Paste Claude's reply here", text: $text, axis: .vertical).font(.callout).lineLimit(4...9).accessibilityIdentifier("reply")
                        HStack {
                            PasteButton(payloadType: String.self) { strings in text = strings.joined(separator: "\n") }
                                .buttonBorderShape(.capsule).tint(.brand).controlSize(.large)
                            Spacer()
                            if !text.isEmpty { Button("Clear") { text = "" }.buttonStyle(Pill(look: .soft, height: 44, wide: false)) }
                        }
                    }.bubble(30)
                    if !usable.isEmpty {
                        SectionTitle("This will be added")
                        VStack(spacing: 0) {
                            ForEach(usable, id: \.self) { i in
                                Button { if off.contains(i) { off.remove(i) } else { off.insert(i) } } label: { row(items[i], on: !off.contains(i)) }.buttonStyle(.plain)
                                if i != usable.last { Divider() }
                            }
                        }.bubble(26, padding: 14)
                    } else if !text.trimmed.isEmpty {
                        if let project {
                            Text("There are no task or note lines in this. You can keep the whole thing as a note.").font(.callout).foregroundStyle(Color.quiet)
                            Button("Save it as a note") { store.add(Note(text: text.trimmed), to: project.id); dismiss() }.buttonStyle(Pill(look: .white))
                        } else {
                            Text("There are no PROJECT lines in this, so the app can't tell where it goes. Open the project and use Send to Claude, then Add the reply.").font(.callout).foregroundStyle(Color.quiet)
                        }
                    }
                }.padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.ground).navigationTitle(project == nil ? "Paste from Claude" : "Add the reply").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .safeAreaInset(edge: .bottom) {
                if !usable.isEmpty {
                    Button(chosen.count == 1 ? "Add 1 thing" : "Add \(chosen.count) things") {
                        store.apply(chosen.map { items[$0] }, to: project?.id, area: area)
                        dismiss()
                    }.buttonStyle(Pill(height: 54)).disabled(chosen.isEmpty).padding(.horizontal, 20).padding(.vertical, 10).background(Color.ground).accessibilityIdentifier("apply-reply")
                }
            }
        }.fontDesign(.rounded)
        .onChange(of: text) { off = [] }
    }

    private func label(_ kind: PlannerUpdate.Kind) -> String {
        switch kind {
        case .project: "Project"
        case .task(let column): "Task in \(column.name)"
        case .done: "Mark finished"
        case .note: "Note"
        }
    }

    private func row(_ item: PlannerUpdate.Item, on: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(on ? Color.good : .quiet)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.text).font(.body.weight(.semibold)).multilineTextAlignment(.leading)
                Text(label(item.kind)).font(.footnote).foregroundStyle(Color.quiet)
            }
            Spacer(minLength: 0)
        }.padding(.vertical, 8).frame(minHeight: 48).contentShape(.rect)
    }
}
