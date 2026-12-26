#if canImport(SwiftUI)
import SwiftUI
import StudyCore

/// Dark-first palette for the study screens. Self-contained mirror of the app's
/// `Theme` (Design/Theme.swift) so the package has no dependency on the app.
public enum StudyTheme {
    // MARK: Colors (match app Theme)
    public static let background = Color(red: 0.043, green: 0.043, blue: 0.063)   // #0B0B10
    public static let surface = Color(red: 0.086, green: 0.086, blue: 0.114)      // #16161D
    public static let surfaceHigh = Color(red: 0.122, green: 0.122, blue: 0.161)  // #1F1F29
    public static let surfaceStroke = Color.white.opacity(0.08)
    public static let accent = Color(red: 0.910, green: 0.220, blue: 0.239)       // vermilion #E8383D
    public static let accentSoft = Color(red: 0.910, green: 0.220, blue: 0.239).opacity(0.18)
    public static let gold = Color(red: 0.949, green: 0.757, blue: 0.306)         // #F2C14E
    public static let textPrimary = Color.white
    public static let textSecondary = Color.white.opacity(0.65)
    public static let textTertiary = Color.white.opacity(0.38)
    public static let correct = Color(red: 0.30, green: 0.84, blue: 0.50)
    public static let wrong = Color(red: 1.00, green: 0.39, blue: 0.37)
    public static let grammarTint = Color(red: 0.40, green: 0.52, blue: 1.00)

    // Gradients / fonts / animations are computed so none is a non-Sendable global.
    public static var accentGradient: LinearGradient {
        LinearGradient(colors: [Color(red: 1.0, green: 0.36, blue: 0.30), Color(red: 0.84, green: 0.14, blue: 0.24)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    public static var words: LinearGradient { accentGradient }
    public static var grammar: LinearGradient {
        LinearGradient(colors: [Color(red: 0.36, green: 0.60, blue: 1.00), Color(red: 0.45, green: 0.32, blue: 0.95)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// Tone colours: 1 red, 2 green, 3 blue, 4 purple, 5 (neutral) gray.
    public static func tone(_ n: Int) -> Color {
        switch n {
        case 1: return Color(red: 1.00, green: 0.39, blue: 0.37)
        case 2: return Color(red: 0.30, green: 0.84, blue: 0.50)
        case 3: return Color(red: 0.36, green: 0.65, blue: 1.00)
        case 4: return Color(red: 0.72, green: 0.50, blue: 1.00)
        default: return Color(white: 0.62)
        }
    }

    // MARK: Type
    public static func hanzi(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded) }
    public static var hanziFont: Font { hanzi(34) }
    public static var title: Font { .system(.title2, design: .rounded, weight: .bold) }
    public static var headline: Font { .system(.headline, design: .rounded, weight: .semibold) }
    public static var body: Font { .system(.body, design: .rounded) }
    public static var caption: Font { .system(.caption, design: .rounded, weight: .medium) }

    // MARK: Spacing / radius
    public static let s1: CGFloat = 4
    public static let s2: CGFloat = 8
    public static let s3: CGFloat = 12
    public static let s4: CGFloat = 16
    public static let s5: CGFloat = 24
    public static let radius: CGFloat = 20

    public static var spring: Animation { .spring(response: 0.38, dampingFraction: 0.8) }

    /// Colour per sentence role (grammar example colouring + legend).
    public static func color(_ role: SentencePart.Role) -> Color {
        switch role {
        case .subject: return Color(red: 0.36, green: 0.65, blue: 1.00)
        case .verb: return Color(red: 1.00, green: 0.42, blue: 0.40)
        case .object: return Color(red: 0.30, green: 0.84, blue: 0.50)
        case .time: return Color(red: 1.00, green: 0.66, blue: 0.22)
        case .place: return Color(red: 0.18, green: 0.82, blue: 0.82)
        case .measure: return Color(red: 0.80, green: 0.56, blue: 1.00)
        case .negation: return Color(red: 1.00, green: 0.30, blue: 0.62)
        case .particle: return Color(red: 0.74, green: 0.74, blue: 0.80)
        case .adjective: return Color(red: 0.95, green: 0.76, blue: 0.31)
        case .adverb: return Color(red: 0.62, green: 0.88, blue: 0.34)
        case .question: return Color(red: 1.00, green: 0.55, blue: 0.25)
        case .connector: return Color(red: 0.58, green: 0.72, blue: 0.96)
        case .other: return Color.white.opacity(0.8)
        }
    }
}

struct StudyCard: ViewModifier {
    var radius: CGFloat = StudyTheme.radius
    var fill: Color = StudyTheme.surface

    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(StudyTheme.surfaceStroke, lineWidth: 1))
    }
}

extension View {
    func studyCard(radius: CGFloat = StudyTheme.radius, fill: Color = StudyTheme.surface) -> some View {
        modifier(StudyCard(radius: radius, fill: fill))
    }

    /// Dark background, hidden list/scroll background, inline title on iOS.
    func studyScreen(_ title: String) -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(StudyTheme.background.ignoresSafeArea())
            .navigationTitle(title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
    }

    /// Standard row look inside a dark `List`.
    func studyRow() -> some View {
        self.listRowBackground(StudyTheme.surface)
            .listRowSeparatorTint(StudyTheme.surfaceStroke)
    }
}

/// Thin rounded progress bar.
struct StudyProgressBar: View {
    var value: Double
    var tint: Color = StudyTheme.accent
    var height: CGFloat = 6

    private var clamped: Double { max(0, min(1, value)) }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.08))
                Capsule().fill(tint).frame(width: CGFloat(clamped) * geo.size.width)
            }
        }
        .frame(height: height)
        .animation(StudyTheme.spring, value: clamped)
        .accessibilityElement()
        .accessibilityLabel(Text("Progress"))
        .accessibilityValue(Text("\(Int((clamped * 100).rounded())) percent"))
    }
}

/// Circular progress ring with an optional centre percentage.
struct StudyProgressRing: View {
    var value: Double
    var tint: Color = StudyTheme.accent
    var lineWidth: CGFloat = 5
    var showsPercent: Bool = true

    private var clamped: Double { max(0, min(1, value)) }

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: CGFloat(clamped))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if showsPercent {
                Text("\(Int((clamped * 100).rounded()))%")
                    .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(StudyTheme.textPrimary)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .padding(lineWidth + 2)
            }
        }
        .animation(StudyTheme.spring, value: clamped)
        .accessibilityElement()
        .accessibilityLabel(Text("Progress"))
        .accessibilityValue(Text("\(Int((clamped * 100).rounded())) percent"))
    }
}

/// Small rounded label (part of speech, HSK, score...).
struct Chip: View {
    var text: String
    var color: Color = StudyTheme.textSecondary

    var body: some View {
        Text(verbatim: text)
            .font(.system(.caption2, design: .rounded, weight: .semibold))
            .padding(.horizontal, 7).padding(.vertical, 3)
            .foregroundStyle(color)
            .background(Capsule().fill(color.opacity(0.15)))
    }
}

/// Pinyin with each syllable coloured by its tone (heuristic split, see `Pinyin`).
struct ToneText: View {
    let pinyin: String
    var font: Font = StudyTheme.headline

    /// Built only from `Text` values so `+` concatenation is valid.
    static func text(_ pinyin: String) -> Text {
        Pinyin.segments(pinyin).reduce(Text(verbatim: "")) { acc, seg in
            let colour: Color = seg.tone.map { StudyTheme.tone($0) } ?? StudyTheme.textSecondary
            return acc + Text(verbatim: seg.text).foregroundColor(colour)
        }
    }

    var body: some View {
        Self.text(pinyin)
            .font(font)
            .accessibilityLabel(Text(verbatim: pinyin))
    }
}

/// Icon + title + message (+ optional action) for empty and error states.
struct StudyEmptyState: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: StudyTheme.s4) {
            ZStack {
                Circle().fill(StudyTheme.accentSoft).frame(width: 88, height: 88)
                Image(systemName: symbol)
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(StudyTheme.accentGradient)
            }
            .accessibilityHidden(true)
            Text(verbatim: title)
                .font(StudyTheme.title)
                .foregroundStyle(StudyTheme.textPrimary)
                .multilineTextAlignment(.center)
            Text(verbatim: message)
                .font(StudyTheme.body)
                .foregroundStyle(StudyTheme.textSecondary)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(action: action) {
                    Text(verbatim: actionTitle)
                }
                .buttonStyle(StudyPrimaryButtonStyle())
                .padding(.top, StudyTheme.s2)
            }
        }
        .padding(StudyTheme.s5)
        .frame(maxWidth: 360)
        .frame(maxWidth: .infinity)
    }
}

/// Accent gradient capsule (mirrors the app's PrimaryButtonStyle).
struct StudyPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(StudyTheme.headline)
            .foregroundStyle(Color.white)
            .padding(.horizontal, 22).padding(.vertical, 13)
            .frame(maxWidth: .infinity)
            .background(Capsule().fill(StudyTheme.accentGradient))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Quiet capsule on a raised surface (mirrors SecondaryButtonStyle).
struct StudySecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(StudyTheme.headline)
            .foregroundStyle(StudyTheme.textPrimary)
            .padding(.horizontal, 22).padding(.vertical, 13)
            .frame(maxWidth: .infinity)
            .background(Capsule().fill(StudyTheme.surfaceHigh))
            .overlay(Capsule().strokeBorder(StudyTheme.surfaceStroke))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Subtle scale-on-press for tappable cards.
struct StudyPressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
#endif
