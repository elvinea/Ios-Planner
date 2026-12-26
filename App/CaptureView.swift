import SwiftUI

/// Wraps chips on to as many lines as they need.
struct Flow: Layout {
    var spacing: CGFloat = 10
    private func place(_ width: CGFloat, _ subviews: Subviews) -> (points: [CGPoint], size: CGSize) {
        var points: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(ProposedViewSize(width: width, height: nil))
            if x > 0, x + size.width > width { x = 0; y += line + spacing; line = 0 }
            points.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            line = max(line, size.height)
            widest = max(widest, x - spacing)
        }
        return (points, CGSize(width: widest, height: y + line))
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let size = place(width, subviews).size
        return CGSize(width: width.isFinite ? width : size.width, height: size.height)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, point) in zip(subviews, place(bounds.width, subviews).points) {
            view.place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), proposal: ProposedViewSize(width: bounds.width, height: nil))
        }
    }
}

struct ProjectChips: View {
    @Environment(Store.self) private var store
    var area: Area
    @Binding var picked: UUID?
    var body: some View {
        Flow {
            ForEach(store.projects(in: area) + store.projects(in: area, parked: true)) { project in
                let on = project.id == picked
                Button { picked = project.id } label: {
                    HStack(spacing: 8) { ProjectTile(project: project, size: 36); Text(project.name).font(.subheadline.weight(.bold)).lineLimit(1) }
                        .padding(.leading, 7).padding(.trailing, 16).frame(minHeight: 50)
                        .foregroundStyle(on ? .white : Color.ink).background(on ? Color.brand : .white, in: .capsule)
                }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("chip-\(project.name)")
            }
        }
    }
}

/// The plus button. Also used to file something from "Still to sort".
struct CaptureView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var area: Area
    @State private var text: String
    @State private var images: [String]
    @State private var project: UUID?
    @State private var asNote = false
    @State private var addingProject = false
    @State private var leaving = false
    @FocusState private var typing: Bool
    private let inbox: InboxItem?

    init(area: Area, inbox: InboxItem? = nil) {
        self.inbox = inbox
        _area = State(initialValue: inbox?.area ?? area)
        _text = State(initialValue: inbox?.text ?? "")
        _images = State(initialValue: inbox?.images ?? [])
    }

    private var empty: Bool { text.trimmed.isEmpty && images.isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 14) {
                        TextField("What's the idea?", text: $text, axis: .vertical).font(.title3.weight(.semibold)).lineLimit(2...12)
                            .focused($typing).accessibilityIdentifier("idea")
                        if !images.isEmpty { PictureRow(ids: images) { id in images.removeAll { $0 == id } } }
                        AddPictures(images: $images, text: $text)
                    }.bubble(32, padding: 18)
                    HStack { SectionTitle("Which project?"); Spacer(); AreaSwitch(area: $area) }
                    ProjectChips(area: area, picked: $project)
                    Button { addingProject = true } label: { Label("New project", systemImage: "plus") }.buttonStyle(Pill(look: .white, height: 48, wide: false))
                    BubblePicker(label: "Save as", options: [(false, "Card on the board"), (true, "Just a note")], value: $asNote)
                }.padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.ground)
            .navigationTitle(inbox == nil ? "New idea" : "File it").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { if inbox == nil && !empty { leaving = true } else { dismiss() } } } }
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 10) {
                    if inbox == nil {
                        Button("Sort it later") { store.addToInbox(InboxItem(text: text.trimmed, images: images, area: area)); dismiss() }
                            .buttonStyle(Pill(look: .white, height: 54)).disabled(empty)
                    }
                    Button("Save", action: save).buttonStyle(Pill(height: 54)).disabled(empty || project == nil).accessibilityIdentifier("save-idea")
                }.padding(.horizontal, 20).padding(.vertical, 10).background(Color.ground)
            }
            .confirmationDialog("Throw this idea away?", isPresented: $leaving, titleVisibility: .visible) {
                Button("Throw it away", role: .destructive) { dismiss() }
                Button("Keep it to sort later") { store.addToInbox(InboxItem(text: text.trimmed, images: images, area: area)); dismiss() }
            }
            .sheet(isPresented: $addingProject) { ProjectEditor(project: Project(name: "", area: area), isNew: true) { id in area = store.project(id)?.area ?? area; DispatchQueue.main.async { project = id } } }
        }
        .fontDesign(.rounded)
        .interactiveDismissDisabled(!empty)
        .onChange(of: area) { if store.project(project)?.area != area { project = nil; pickOnly() } }
        .onAppear {
            pickOnly()
            if inbox == nil { typing = true }
        }
    }

    /// With a single project there is nothing to choose.
    private func pickOnly() {
        let all = store.projects(in: area)
        if project == nil, all.count == 1 { project = all[0].id }
    }

    private func save() {
        guard let project else { return }
        typing = false
        if asNote { store.add(Note(text: text.trimmed, images: images), to: project) }
        else { store.add(Store.card(text: text, images: images), to: project) }
        if let inbox { store.removeFromInbox(inbox.id) }
        dismiss()
    }
}
