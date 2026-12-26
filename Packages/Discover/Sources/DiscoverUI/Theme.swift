#if canImport(SwiftUI)
import SwiftUI

/// Dark-first palette and styles for the Discover screens. Works in light mode too.
public enum DiscoverTheme {
    /// Vermilion → amber, the hero gradient.
    public static let accent = Color(red: 0.95, green: 0.30, blue: 0.26)
    public static let accent2 = Color(red: 1.00, green: 0.67, blue: 0.28)
    public static let jade = Color(red: 0.30, green: 0.85, blue: 0.65)
    public static let ink = Color(red: 0.05, green: 0.05, blue: 0.07)

    public static var heroGradient: LinearGradient {
        LinearGradient(colors: [accent, accent2], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    public static var background: some View {
        ZStack {
            ink
            RadialGradient(colors: [accent.opacity(0.22), .clear], center: .topLeading, startRadius: 0, endRadius: 420)
            RadialGradient(colors: [jade.opacity(0.10), .clear], center: .bottomTrailing, startRadius: 0, endRadius: 380)
        }
        .ignoresSafeArea()
    }

    public static let spring = Animation.spring(response: 0.45, dampingFraction: 0.82)
}

/// Frosted card with a hairline border.
struct GlassCard: ViewModifier {
    var padding: CGFloat = 18
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [.white.opacity(0.18), .white.opacity(0.03)],
                                                 startPoint: .top, endPoint: .bottom), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.35), radius: 18, y: 10)
    }
}

extension View {
    func glassCard(padding: CGFloat = 18) -> some View { modifier(GlassCard(padding: padding)) }
}

/// Small rounded label, e.g. "HSK 2".
struct Pill: View {
    var text: String
    var color: Color = DiscoverTheme.accent
    var body: some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .textCase(.uppercase)
            .kerning(0.6)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(color.opacity(0.18), in: Capsule())
            .foregroundStyle(color)
    }
}

/// Press feedback: scales down slightly while pressed.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Section header used on the Discover home.
struct SectionHeader: View {
    var title: String
    var subtitle: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.title3.weight(.bold))
            if let subtitle { Text(subtitle).font(.subheadline).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

enum Haptics {
    @MainActor static func tap() {
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        #endif
    }
    @MainActor static func success() {
        #if os(iOS)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }
}
#endif
