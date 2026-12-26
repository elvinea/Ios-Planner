import SwiftUI

@main
struct PlannerApp: App {
    @State private var store = PlannerApp.makeStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .fontDesign(.rounded)
                .foregroundStyle(Color.ink)
                .tint(.brand)
                .preferredColorScheme(.light)
        }
    }

    @MainActor private static func makeStore() -> Store {
        #if DEBUG
        if CommandLine.arguments.contains("-demo") { return Demo.store() }
        if CommandLine.arguments.contains("-empty") { return Demo.empty() }
        #endif
        return Store()
    }
}

enum Screen: String, CaseIterable { case board = "Board", next = "Next up", projects = "Projects"
    var icon: String { self == .board ? "rectangle.split.3x1.fill" : self == .next ? "arrow.right.circle.fill" : "folder.fill" }
}

struct RootView: View {
    @Environment(Store.self) private var store
    @Environment(\.verticalSizeClass) private var height
    @AppStorage("area") private var area = Area.personal
    @State private var screen = Screen.board
    @State private var path: [UUID] = []
    @State private var capturing = false
    @State private var openCard: BoardCard?

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if height == .compact && screen == .board {
                    DeskBoard(area: $area, openCard: $openCard) { capturing = true }
                } else {
                    Group {
                        switch screen {
                        case .board: BoardView(area: $area, openCard: $openCard, openProject: open)
                        case .next: NextUpView(area: $area, openCard: $openCard, openProject: open)
                        case .projects: ProjectsView(area: $area, openCard: $openCard, openProject: open)
                        }
                    }
                    .safeAreaInset(edge: .bottom, spacing: 0) { bar }
                    .ignoresSafeArea(.keyboard, edges: .bottom)
                }
            }
            .background(Color.ground.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: UUID.self) { ProjectPage(id: $0, openCard: $openCard) }
        }
        .sheet(isPresented: $capturing) { CaptureView(area: area) }
        .sheet(item: $openCard) { CardSheet(item: $0) }
        .alert("Something went wrong", isPresented: Binding(get: { store.problem != nil }, set: { if !$0 { store.problem = nil } })) {
            Button("OK") {}
        } message: { Text(store.problem ?? "") }
    }

    private func open(_ id: UUID) { path.append(id) }

    private var bar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 0) {
                ForEach(Screen.allCases, id: \.self) { item in
                    let on = item == screen
                    Button { withAnimation(.spring(duration: 0.3, bounce: 0.3)) { screen = item } } label: {
                        VStack(spacing: 2) {
                            Image(systemName: item.icon).font(.system(size: 18, weight: .semibold))
                            Text(item.rawValue).font(.system(size: 12, weight: .bold, design: .rounded))
                        }
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .foregroundStyle(on ? Color.brandDark : .quiet)
                        .background(on ? Color(hex: 0xDCEBFD) : .clear, in: .capsule)
                        .contentShape(.capsule)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .accessibilityIdentifier("tab-\(item.rawValue)")
                }
            }
            .padding(6).background(.white, in: .capsule)
            .shadow(color: Color(hex: 0x283250).opacity(0.14), radius: 12, y: 6)
            Button { capturing = true } label: {
                Image(systemName: "plus").font(.title.weight(.bold)).foregroundStyle(.white)
                    .frame(width: 64, height: 64).background(Color.brand, in: .circle)
                    .shadow(color: Color.brand.opacity(0.3), radius: 10, y: 6)
            }
            .accessibilityLabel("New idea").accessibilityIdentifier("add")
        }
        .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 4)
    }
}
