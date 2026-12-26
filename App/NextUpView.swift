import SwiftUI

struct NextUpView: View {
    @Environment(Store.self) private var store
    @Binding var area: Area
    @Binding var openCard: BoardCard?
    var openProject: (UUID) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenTitle(text: "Next up") { AreaSwitch(area: $area) }
                let steps = store.nextUp(area)
                if let first = steps.first { hero(first).id(first.id).transition(.scale(scale: 0.95).combined(with: .opacity)) }
                else { EmptyBubble(icon: "sun.max.fill", title: "All clear", text: "Add a task to a project and its next step shows here.") }
                if steps.count > 1 {
                    SectionTitle("One step for each project")
                    VStack(spacing: 0) {
                        ForEach(steps.dropFirst()) { item in
                            Button { openCard = item } label: {
                                HStack(spacing: 12) {
                                    ProjectTile(project: item.project, size: 44)
                                    VStack(alignment: .leading) {
                                        Text(item.card.title).font(.headline).multilineTextAlignment(.leading)
                                        Text(item.project.name).font(.subheadline).foregroundStyle(Color.quiet)
                                    }
                                    Spacer(minLength: 0)
                                }.padding(.vertical, 10).contentShape(.rect)
                            }.buttonStyle(.plain)
                            if item.id != steps.last?.id { Divider() }
                        }
                    }.bubble(26, padding: 6 + 8)
                }
                let parked = store.projects(in: area, parked: true)
                if !parked.isEmpty {
                    Text(parked.count == 1 ? "1 parked project is hidden" : "\(parked.count) parked projects are hidden")
                        .font(.subheadline).foregroundStyle(Color.quiet).frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 16)
        }.scrollIndicators(.hidden)
    }

    private func hero(_ item: BoardCard) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Button { openCard = item } label: {
                HStack(spacing: 12) {
                    ProjectTile(project: item.project, size: 56)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.project.name).font(.subheadline).foregroundStyle(Color.quiet)
                        Text(item.card.title).font(.title2.weight(.heavy)).multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0)
                }.contentShape(.rect)
            }.buttonStyle(.plain)
            if let left = item.project.notes.filter({ !$0.text.trimmed.isEmpty }).max(by: { $0.created < $1.created }) {
                Button { openProject(item.project.id) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Your last note").font(.footnote.weight(.bold)).foregroundStyle(Color.quiet)
                        Text(left.text).font(.callout).lineLimit(4).multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(14)
                    .background(Color.ground, in: .rect(cornerRadius: 18, style: .continuous))
                }.buttonStyle(.plain)
            }
            HStack(spacing: 10) {
                Button("Done") { withAnimation(.spring) { store.move(item.id, to: .done) } }.buttonStyle(Pill())
                Button("Not now") { withAnimation(.spring) { store.edit(item.project.id) { $0.snoozed = Date() } } }.buttonStyle(Pill(look: .soft))
            }
        }.bubble(32, padding: 20)
    }
}
