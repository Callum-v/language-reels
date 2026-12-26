import SwiftUI
import UIKit

enum Theme {
    // MARK: Colors (dark-first)
    static let bg = Color(red: 0.043, green: 0.043, blue: 0.063)
    static let surface = Color(red: 0.086, green: 0.086, blue: 0.114)
    static let surfaceHigh = Color(red: 0.122, green: 0.122, blue: 0.161)
    static let stroke = Color.white.opacity(0.08)
    static let accent = Color(red: 0.910, green: 0.220, blue: 0.239)
    static let accentSoft = Color(red: 0.910, green: 0.220, blue: 0.239).opacity(0.18)
    static let gold = Color(red: 0.949, green: 0.757, blue: 0.306)
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.65)
    static let textTertiary = Color.white.opacity(0.38)

    /// Tone colours: 1 red, 2 green, 3 blue, 4 purple, 5 (neutral) gray.
    static func tone(_ n: Int) -> Color {
        switch n {
        case 1: return Color(red: 1.00, green: 0.39, blue: 0.37)
        case 2: return Color(red: 0.30, green: 0.84, blue: 0.50)
        case 3: return Color(red: 0.36, green: 0.65, blue: 1.00)
        case 4: return Color(red: 0.72, green: 0.50, blue: 1.00)
        default: return Color(white: 0.62)
        }
    }

    static let gradientAccent = LinearGradient(
        colors: [Color(red: 1.0, green: 0.36, blue: 0.30), Color(red: 0.84, green: 0.14, blue: 0.24)],
        startPoint: .topLeading, endPoint: .bottomTrailing)

    static let gradientReel = LinearGradient(
        colors: [.clear, Color.black.opacity(0.35), Color.black.opacity(0.85)],
        startPoint: .top, endPoint: .bottom)

    // MARK: Type
    static func hanzi(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded) }
    static let title = Font.system(.title2, design: .rounded, weight: .bold)
    static let headline = Font.system(.headline, design: .rounded, weight: .semibold)
    static let body = Font.system(.body, design: .rounded)
    static let caption = Font.system(.caption, design: .rounded, weight: .medium)
    static let mono = Font.system(.footnote, design: .monospaced)

    // MARK: Spacing / radius
    static let s1: CGFloat = 4
    static let s2: CGFloat = 8
    static let s3: CGFloat = 12
    static let s4: CGFloat = 16
    static let s5: CGFloat = 24
    static let s6: CGFloat = 32
    static let radius: CGFloat = 20
}

enum Haptics {
    static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func soft() { UIImpactFeedbackGenerator(style: .soft).impactOccurred() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
    static func select() { UISelectionFeedbackGenerator().selectionChanged() }
}
