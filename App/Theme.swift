import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
    static let ink = Color(hex: 0x1C1C1E)
    static let quiet = Color(hex: 0x636368)
    static let ground = Color(hex: 0xF2F2F7)
    static let brand = Color(hex: 0x0066D6)
    static let brandDark = Color(hex: 0x0058BA)
    static let brandSoft = Color(hex: 0xE4F0FE)
    static let good = Color(hex: 0x1E7F45)
}

enum Tint: String, Codable, CaseIterable, Identifiable {
    case blue, orange, pink, purple, green, teal, yellow
    var id: String { rawValue }
    private var pair: (UInt32, UInt32) {
        switch self {
        case .blue: (0xD3E8FF, 0x0B57B0)
        case .orange: (0xFFE3C2, 0x9A4B00)
        case .pink: (0xFFD9E1, 0xB0224F)
        case .purple: (0xE7DDFF, 0x6236B8)
        case .green: (0xCFF3DC, 0x13703B)
        case .teal: (0xCDF1F3, 0x0B6570)
        case .yellow: (0xFFF0B8, 0x7A5600)
        }
    }
    var soft: Color { Color(hex: pair.0) }
    var ink: Color { Color(hex: pair.1) }
}

let projectIcons = ["star.fill", "tag.fill", "applewatch", "ruler.fill", "gamecontroller.fill", "display", "iphone", "cup.and.saucer.fill",
                    "flag.fill", "hammer.fill", "wrench.and.screwdriver.fill", "gearshape.fill", "cube.fill", "doc.text.fill", "book.fill",
                    "video.fill", "tv.fill", "figure.run", "airplane", "house.fill", "cart.fill", "chart.bar.fill", "globe", "lightbulb.fill"]

struct ProjectTile: View {
    var project: Project
    var size: CGFloat = 48
    var body: some View {
        Image(systemName: project.icon)
            .font(.system(size: size * 0.44, weight: .semibold))
            .foregroundStyle(project.tint.ink)
            .frame(width: size, height: size)
            .background(project.tint.soft, in: .rect(cornerRadius: size * 0.33, style: .continuous))
            .accessibilityHidden(true)
    }
}

extension View {
    /// Goes on the shape behind the content, never the content, or the text gets a shadow too.
    func softShadow() -> some View { shadow(color: Color(hex: 0x283250).opacity(0.07), radius: 9, y: 5) }

    func bubble(_ radius: CGFloat = 26, padding: CGFloat = 16) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { RoundedRectangle(cornerRadius: radius, style: .continuous).fill(.white).softShadow() }
    }
}

struct Pill: ButtonStyle {
    enum Look { case main, soft, white, danger }
    var look: Look = .main
    var height: CGFloat = 50
    var wide = true
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 18)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: height)
            .foregroundStyle(look == .main ? .white : look == .danger ? Color(hex: 0xB3261E) : Color.brandDark)
            .background(look == .main ? Color.brand : look == .soft ? .brandSoft : look == .danger ? Color(hex: 0xFDE7E5) : .white, in: .capsule)
            .opacity(enabled ? 1 : 0.4)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(duration: 0.25, bounce: 0.4), value: configuration.isPressed)
    }
}

/// White or blue pill of choices, used for Personal/Work and the like.
struct BubblePicker<Value: Hashable>: View {
    var label: String
    var options: [(Value, String)]
    @Binding var value: Value
    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.0) { option, name in
                let on = option == value
                Button { withAnimation(.spring(duration: 0.3, bounce: 0.3)) { value = option } } label: {
                    Text(name).font(.subheadline.weight(.bold)).lineLimit(1)
                        .padding(.horizontal, 14).frame(minHeight: 44)
                        .foregroundStyle(on ? .white : Color.quiet)
                        .background(on ? Color.ink : .clear, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("pick-\(name)")
            }
        }
        .padding(3)
        .background { Capsule().fill(.white).softShadow() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

struct AreaSwitch: View {
    @Binding var area: Area
    var body: some View { BubblePicker(label: "Area", options: Area.allCases.map { ($0, $0.name) }, value: $area) }
}

struct ScreenTitle<Trailing: View>: View {
    var text: String
    @ViewBuilder var trailing: Trailing
    var body: some View {
        HStack {
            Text(text).font(.largeTitle.weight(.heavy)).lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 12)
            trailing
        }
    }
}

struct SectionTitle: View {
    var text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).font(.headline).foregroundStyle(Color.quiet).accessibilityAddTraits(.isHeader) }
}

struct EmptyBubble: View {
    var icon: String, title: String, text: String
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 34, weight: .semibold)).foregroundStyle(Color.brand)
                .frame(width: 76, height: 76).background(Color.brandSoft, in: .rect(cornerRadius: 26, style: .continuous))
            Text(title).font(.title3.weight(.bold))
            Text(text).font(.body).foregroundStyle(Color.quiet).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 36).padding(.horizontal, 24)
    }
}

