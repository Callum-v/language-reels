import SwiftUI
import PracticeCore

/// Dark-first palette and styles shared by all practice screens.
public enum PracticeTheme {
    public static let background = Color(red: 11.0 / 255, green: 11.0 / 255, blue: 16.0 / 255)  // matches app Theme.bg
    public static let surface = Color.white.opacity(0.06)
    public static let surfaceStroke = Color.white.opacity(0.09)
    public static let textPrimary = Color.white
    public static let textSecondary = Color.white.opacity(0.62)
    public static let correct = Color(red: 0.20, green: 0.84, blue: 0.56)
    public static let almost = Color(red: 1.00, green: 0.76, blue: 0.28)
    public static let wrong = Color(red: 1.00, green: 0.36, blue: 0.40)
    public static let accent = Color(red: 232.0 / 255, green: 56.0 / 255, blue: 61.0 / 255)  // vermilion, matches app Theme.accent

    /// One gradient per mode so each feels distinct.
    public static func gradient(_ mode: PracticeMode) -> LinearGradient {
        let c: [Color]
        switch mode {
        case .tones: c = [Color(red: 0.99, green: 0.36, blue: 0.42), Color(red: 0.72, green: 0.20, blue: 0.62)]
        case .listening: c = [Color(red: 0.26, green: 0.56, blue: 1.00), Color(red: 0.42, green: 0.30, blue: 0.95)]
        case .pinyinTyping: c = [Color(red: 0.13, green: 0.80, blue: 0.68), Color(red: 0.10, green: 0.50, blue: 0.80)]
        case .clipQuiz: c = [Color(red: 1.00, green: 0.66, blue: 0.24), Color(red: 0.96, green: 0.36, blue: 0.24)]
        }
        return LinearGradient(colors: c, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// Tone colours, same convention as the app's Theme.tone(_:): 1 red, 2 green, 3 blue, 4 purple, neutral grey.
    public static func color(_ tone: Tone) -> Color {
        switch tone {
        case .first: return Color(red: 1.00, green: 0.38, blue: 0.38)
        case .second: return Color(red: 0.30, green: 0.82, blue: 0.48)
        case .third: return Color(red: 0.34, green: 0.60, blue: 1.00)
        case .fourth: return Color(red: 0.70, green: 0.45, blue: 1.00)
        case .neutral: return Color.white.opacity(0.55)
        }
    }

    public static let hanziFont = Font.system(size: 64, weight: .semibold, design: .serif)
    public static let spring = Animation.spring(response: 0.38, dampingFraction: 0.78)
    public static let snappy = Animation.spring(response: 0.25, dampingFraction: 0.85)
}

/// Frosted card background.
struct GlassCard: ViewModifier {
    var radius: CGFloat = 22
    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(PracticeTheme.surface))
            )
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(PracticeTheme.surfaceStroke, lineWidth: 1))
    }
}

extension View {
    func glassCard(radius: CGFloat = 22) -> some View { modifier(GlassCard(radius: radius)) }

    /// Full-screen cover on iOS, sheet elsewhere (macOS has no fullScreenCover).
    @ViewBuilder
    func practiceCover<Item: Identifiable, C: View>(item: Binding<Item?>, @ViewBuilder content: @escaping (Item) -> C) -> some View {
        #if os(iOS)
        fullScreenCover(item: item, content: content)
        #else
        sheet(item: item, content: content)
        #endif
    }
}

/// Background with a soft glow in the mode's colour.
struct PracticeBackground: View {
    var mode: PracticeMode?
    var body: some View {
        ZStack {
            PracticeTheme.background
            if let mode {
                PracticeTheme.gradient(mode)
                    .frame(width: 420, height: 420)
                    .blur(radius: 140)
                    .opacity(0.35)
                    .offset(x: -120, y: -320)
            }
        }
        .ignoresSafeArea()
    }
}

/// Scale-on-press for custom buttons.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(PracticeTheme.snappy, value: configuration.isPressed)
    }
}
