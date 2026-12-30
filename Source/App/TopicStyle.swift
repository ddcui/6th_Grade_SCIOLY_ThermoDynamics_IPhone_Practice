import SwiftUI

/// A color a student can give an event. Each swatch has a light-mode color, a brighter
/// dark-mode color and a deep shade for gradients.
enum Swatch: String, CaseIterable, Identifiable {
    case ruby, coral, ember, apricot, gold, lemon, olive, lime
    case leaf, forest, jade, mint, teal, lagoon, sky, ocean
    case cobalt, navy, indigo, violet, lavender, plum, orchid, magenta
    case rose, blush, wine, copper, cocoa, sand, slate, graphite

    // The order and count determine the original default for every topic.
    static let defaults: [Swatch] = [.ember, .ocean, .forest, .violet, .teal, .rose, .gold, .indigo]

    var id: String { rawValue }
    var name: String { rawValue.capitalized }

    private var rgb: (light: (Double, Double, Double), dark: (Double, Double, Double), deep: (Double, Double, Double)) {
        switch self {
        case .ember: ((0.86, 0.34, 0.12), (1.00, 0.56, 0.30), (0.55, 0.18, 0.06))
        case .ocean: ((0.09, 0.42, 0.84), (0.42, 0.67, 1.00), (0.05, 0.20, 0.45))
        case .forest: ((0.12, 0.52, 0.31), (0.40, 0.82, 0.58), (0.05, 0.28, 0.17))
        case .violet: ((0.46, 0.27, 0.80), (0.72, 0.58, 1.00), (0.25, 0.12, 0.45))
        case .teal: ((0.04, 0.52, 0.56), (0.38, 0.84, 0.86), (0.03, 0.28, 0.31))
        case .rose: ((0.82, 0.22, 0.42), (1.00, 0.52, 0.64), (0.48, 0.10, 0.24))
        case .gold: ((0.74, 0.52, 0.04), (1.00, 0.82, 0.37), (0.45, 0.30, 0.02))
        case .indigo: ((0.23, 0.25, 0.68), (0.56, 0.58, 1.00), (0.12, 0.13, 0.38))
        case .ruby: ((0.76, 0.09, 0.16), (1.00, 0.32, 0.40), (0.45, 0.03, 0.10))
        case .coral: ((0.88, 0.29, 0.25), (1.00, 0.48, 0.41), (0.54, 0.14, 0.12))
        case .apricot: ((0.85, 0.46, 0.17), (1.00, 0.68, 0.42), (0.51, 0.26, 0.07))
        case .lemon: ((0.68, 0.60, 0.02), (0.98, 0.92, 0.29), (0.40, 0.34, 0.01))
        case .olive: ((0.41, 0.46, 0.09), (0.70, 0.76, 0.35), (0.22, 0.26, 0.04))
        case .lime: ((0.44, 0.62, 0.05), (0.74, 0.94, 0.26), (0.23, 0.35, 0.02))
        case .leaf: ((0.21, 0.55, 0.11), (0.49, 0.86, 0.28), (0.09, 0.31, 0.05))
        case .jade: ((0.00, 0.45, 0.34), (0.16, 0.76, 0.55), (0.00, 0.24, 0.18))
        case .mint: ((0.08, 0.62, 0.50), (0.54, 0.97, 0.76), (0.02, 0.34, 0.28))
        case .lagoon: ((0.00, 0.45, 0.59), (0.16, 0.74, 0.90), (0.00, 0.24, 0.33))
        case .sky: ((0.10, 0.56, 0.82), (0.54, 0.84, 1.00), (0.04, 0.30, 0.49))
        case .cobalt: ((0.16, 0.29, 0.84), (0.34, 0.50, 1.00), (0.07, 0.14, 0.50))
        case .navy: ((0.12, 0.24, 0.43), (0.39, 0.54, 0.76), (0.05, 0.12, 0.24))
        case .lavender: ((0.56, 0.41, 0.80), (0.82, 0.71, 1.00), (0.32, 0.22, 0.54))
        case .plum: ((0.49, 0.16, 0.53), (0.75, 0.44, 0.79), (0.29, 0.07, 0.32))
        case .orchid: ((0.68, 0.23, 0.77), (0.90, 0.55, 1.00), (0.39, 0.10, 0.46))
        case .magenta: ((0.77, 0.10, 0.54), (1.00, 0.40, 0.78), (0.46, 0.04, 0.32))
        case .blush: ((0.81, 0.36, 0.52), (1.00, 0.67, 0.79), (0.50, 0.17, 0.31))
        case .wine: ((0.55, 0.09, 0.24), (0.86, 0.38, 0.53), (0.32, 0.04, 0.13))
        case .copper: ((0.65, 0.33, 0.17), (0.90, 0.54, 0.34), (0.38, 0.17, 0.08))
        case .cocoa: ((0.44, 0.29, 0.23), (0.75, 0.56, 0.46), (0.25, 0.15, 0.11))
        case .sand: ((0.61, 0.49, 0.32), (0.89, 0.77, 0.59), (0.36, 0.27, 0.15))
        case .slate: ((0.31, 0.41, 0.52), (0.61, 0.73, 0.85), (0.16, 0.23, 0.32))
        case .graphite: ((0.27, 0.28, 0.32), (0.68, 0.69, 0.73), (0.13, 0.14, 0.17))
        }
    }

    /// The color for the current appearance.
    func tint(_ scheme: ColorScheme) -> Color {
        let (r, g, b) = scheme == .dark ? rgb.dark : rgb.light
        return Color(red: r, green: g, blue: b)
    }

    var deep: Color {
        let (r, g, b) = rgb.deep
        return Color(red: r, green: g, blue: b)
    }
}

/// Keeps each event's chosen color on this device. Events without a choice get a stable
/// default, so the same event has the same color on every launch.
@MainActor
final class TopicColors: ObservableObject {
    static let shared = TopicColors()
    private static let key = "HeatLab.topicColors"

    @Published private var chosen: [String: String]

    private init() {
        chosen = UserDefaults.standard.dictionary(forKey: Self.key) as? [String: String] ?? [:]
    }

    func swatch(for topic: Topic) -> Swatch {
        if let raw = chosen[topic.id], let swatch = Swatch(rawValue: raw) { return swatch }
        if topic == .thermodynamics { return .ember }
        let defaults = Swatch.defaults
        return defaults[Int(Self.hash(topic.id) % UInt64(defaults.count))]
    }

    func set(_ swatch: Swatch, for topic: Topic) {
        chosen[topic.id] = swatch.rawValue
        UserDefaults.standard.set(chosen, forKey: Self.key)
    }

    /// A djb2 hash. Swift's built-in hashing changes between launches, so it cannot pick defaults.
    private static func hash(_ text: String) -> UInt64 {
        var value: UInt64 = 5381
        for byte in text.utf8 { value = value &* 33 &+ UInt64(byte) }
        return value
    }
}

private struct TopicSwatchKey: EnvironmentKey {
    static let defaultValue = Swatch.ocean
}

extension EnvironmentValues {
    /// The color of the topic that the enclosing screen belongs to.
    var topicSwatch: Swatch {
        get { self[TopicSwatchKey.self] }
        set { self[TopicSwatchKey.self] = newValue }
    }
}

/// A card tinted with the topic color, so pages are never plain black or white.
private struct TintedPanel: ViewModifier {
    @Environment(\.topicSwatch) private var swatch
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let tint = swatch.tint(scheme)
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background {
                RoundedRectangle(cornerRadius: 22)
                    .fill(Color(uiColor: .secondarySystemGroupedBackground))
                    .overlay(RoundedRectangle(cornerRadius: 22).fill(tint.opacity(scheme == .dark ? 0.18 : 0.09)))
                    .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(tint.opacity(0.28), lineWidth: 1))
            }
    }
}

extension View {
    func panel() -> some View {
        modifier(TintedPanel())
    }

    func primaryAction() -> some View {
        self.buttonStyle(.borderedProminent).controlSize(.large)
            .buttonBorderShape(.roundedRectangle(radius: 15))
    }
}

/// Page background: the topic color fades into the system background.
struct TopicWash: View {
    @Environment(\.topicSwatch) private var swatch
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        LinearGradient(colors: [swatch.tint(scheme).opacity(0.30), swatch.tint(scheme).opacity(0.08),
                                Color(uiColor: .systemGroupedBackground)],
                       startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }
}

/// The chosen swatch has a ring and is announced by VoiceOver.
struct SwatchPicker: View {
    let selected: Swatch
    let choose: (Swatch) -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 4)], spacing: 4) {
            ForEach(Swatch.allCases) { swatch in
                Button { choose(swatch) } label: {
                    Circle()
                        .fill(swatch.tint(scheme))
                        .frame(width: 34, height: 34)
                        .overlay {
                            if swatch == selected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(scheme == .dark ? Color.black : Color.white)
                            }
                        }
                        .overlay {
                            Circle().strokeBorder(swatch.tint(scheme), lineWidth: 2).frame(width: 44, height: 44)
                                .opacity(swatch == selected ? 1 : 0)
                        }
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(swatch.name)
                .accessibilityAddTraits(swatch == selected ? .isSelected : [])
            }
        }
    }
}
