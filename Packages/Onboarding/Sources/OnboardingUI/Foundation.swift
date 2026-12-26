import SwiftUI
import AVFoundation
import OnboardingCore
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Theme (mirrors the app's Design/Theme.swift so the package builds standalone)

public enum OBTheme {
    public static let bg = Color(red: 0.043, green: 0.043, blue: 0.063)
    public static let surface = Color(red: 0.086, green: 0.086, blue: 0.114)
    public static let surfaceHigh = Color(red: 0.122, green: 0.122, blue: 0.161)
    public static let stroke = Color.white.opacity(0.08)
    public static let accent = Color(red: 0.910, green: 0.220, blue: 0.239)
    public static let accentSoft = accent.opacity(0.18)
    public static let gold = Color(red: 0.949, green: 0.757, blue: 0.306)
    public static let success = Color(red: 0.30, green: 0.84, blue: 0.50)
    public static let textPrimary = Color.white
    public static let textSecondary = Color.white.opacity(0.65)
    public static let textTertiary = Color.white.opacity(0.38)

    /// Tone colours, same as the app: 1 red, 2 green, 3 blue, 4 purple, neutral gray.
    public static func tone(_ tone: Tone) -> Color {
        switch tone {
        case .first: Color(red: 1.00, green: 0.39, blue: 0.37)
        case .second: Color(red: 0.30, green: 0.84, blue: 0.50)
        case .third: Color(red: 0.36, green: 0.65, blue: 1.00)
        case .fourth: Color(red: 0.72, green: 0.50, blue: 1.00)
        case .neutral: Color(white: 0.62)
        }
    }

    public static let gradientAccent = LinearGradient(
        colors: [Color(red: 1.0, green: 0.36, blue: 0.30), Color(red: 0.84, green: 0.14, blue: 0.24)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    public static let gradientGold = LinearGradient(
        colors: [Color(red: 1.0, green: 0.85, blue: 0.45), Color(red: 0.93, green: 0.62, blue: 0.20)],
        startPoint: .topLeading, endPoint: .bottomTrailing)

    public static func hanzi(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded) }
    public static let display = Font.system(size: 34, weight: .bold, design: .rounded)
    public static let title = Font.system(.title2, design: .rounded, weight: .bold)
    public static let headline = Font.system(.headline, design: .rounded, weight: .semibold)
    public static let body = Font.system(.body, design: .rounded)
    public static let caption = Font.system(.caption, design: .rounded, weight: .medium)

    public static let s1: CGFloat = 4, s2: CGFloat = 8, s3: CGFloat = 12, s4: CGFloat = 16, s5: CGFloat = 24, s6: CGFloat = 32
    public static let radius: CGFloat = 20

    /// Default spring for every transition in the flow.
    public static let spring = Animation.spring(duration: 0.45, bounce: 0.22)
}

// MARK: - Haptics

public enum OBHaptics {
    public static func tap() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }
    public static func soft() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        #endif
    }
    public static func rigid() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        #endif
    }
    public static func select() {
        #if canImport(UIKit)
        UISelectionFeedbackGenerator().selectionChanged()
        #endif
    }
    public static func success() {
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }
    public static func error() {
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(.error)
        #endif
    }
}

// MARK: - Speech

/// Mandarin text-to-speech with the best installed zh-CN voice. Plays with the silent switch on.
@MainActor
public final class OBSpeaker: NSObject, AVSpeechSynthesizerDelegate {
    public static let shared = OBSpeaker()
    private let synth = AVSpeechSynthesizer()
    /// Text currently being spoken (for "speaking" animations).
    public private(set) var speakingText: String?
    public var onFinish: (() -> Void)?

    private lazy var voice: AVSpeechSynthesisVoice? = {
        let zh = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "zh-CN" }
        return zh.max { $0.quality.rawValue < $1.quality.rawValue } ?? AVSpeechSynthesisVoice(language: "zh-CN")
    }()

    private override init() {
        super.init()
        synth.delegate = self
    }

    /// `slow` uses a learner-friendly rate for single syllables.
    public func speak(_ text: String, slow: Bool = false) {
        guard !text.isEmpty else { return }
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        if session.category != .playback { try? session.setCategory(.playback, options: [.duckOthers]) }
        try? session.setActive(true)
        #endif
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        let u = AVSpeechUtterance(string: text)
        u.voice = voice
        u.rate = slow ? 0.32 : 0.42
        u.preUtteranceDelay = 0.05
        speakingText = text
        synth.speak(u)
    }

    public func stop() { synth.stopSpeaking(at: .immediate) }

    nonisolated public func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        Task { @MainActor in
            self.speakingText = nil
            self.onFinish?()
        }
    }
}

// MARK: - Button styles

/// Accent-gradient capsule with press scale and haptic.
public struct OBPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(OBTheme.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 17)
            .background {
                Capsule().fill(isEnabled ? AnyShapeStyle(OBTheme.gradientAccent) : AnyShapeStyle(OBTheme.surfaceHigh))
            }
            .overlay(Capsule().stroke(.white.opacity(isEnabled ? 0.18 : 0.06), lineWidth: 1))
            .shadow(color: OBTheme.accent.opacity(isEnabled ? 0.35 : 0), radius: 18, y: 8)
            .opacity(isEnabled ? 1 : 0.6)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
            .animation(.easeInOut(duration: 0.2), value: isEnabled)
            .onChange(of: configuration.isPressed) { _, pressed in if pressed { OBHaptics.tap() } }
    }
}

/// Text-only secondary action.
public struct OBGhostButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(OBTheme.body.weight(.medium))
            .foregroundStyle(OBTheme.textSecondary)
            .padding(.vertical, 10)
            .opacity(configuration.isPressed ? 0.5 : 1)
    }
}

/// Press-scale for cards and chips.
public struct OBPressableStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(duration: 0.25, bounce: 0.3), value: configuration.isPressed)
    }
}

// MARK: - Shared components

/// Selectable card row used by placement, motivation and goal screens.
public struct OBChoiceCard<Trailing: View>: View {
    let symbol: String?
    let title: String
    let subtitle: String?
    let selected: Bool
    let multiSelect: Bool
    let action: () -> Void
    @ViewBuilder var trailing: Trailing

    public init(symbol: String? = nil, title: String, subtitle: String? = nil, selected: Bool,
                multiSelect: Bool = false, action: @escaping () -> Void,
                @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.symbol = symbol; self.title = title; self.subtitle = subtitle
        self.selected = selected; self.multiSelect = multiSelect; self.action = action
        self.trailing = trailing()
    }

    public var body: some View {
        Button {
            OBHaptics.select()
            withAnimation(.spring(duration: 0.3, bounce: 0.3)) { action() }
        } label: {
            HStack(spacing: OBTheme.s4) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(selected ? .white : OBTheme.textSecondary)
                        .frame(width: 42, height: 42)
                        .background(selected ? AnyShapeStyle(OBTheme.gradientAccent) : AnyShapeStyle(OBTheme.surfaceHigh),
                                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(OBTheme.headline).foregroundStyle(OBTheme.textPrimary)
                    if let subtitle {
                        Text(subtitle).font(OBTheme.caption).foregroundStyle(OBTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                trailing
                Image(systemName: selected ? (multiSelect ? "checkmark.square.fill" : "checkmark.circle.fill")
                                           : (multiSelect ? "square" : "circle"))
                    .font(.system(size: 22))
                    .foregroundStyle(selected ? OBTheme.accent : OBTheme.textTertiary)
                    .contentTransition(.symbolEffect(.replace))
            }
            .padding(OBTheme.s4)
            .background(selected ? OBTheme.accentSoft : OBTheme.surface,
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(selected ? OBTheme.accent.opacity(0.9) : OBTheme.stroke, lineWidth: selected ? 1.5 : 1))
        }
        .buttonStyle(OBPressableStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Pinyin with each syllable coloured by its tone.
public struct OBToneText: View {
    let pinyin: String
    let size: CGFloat
    public init(_ pinyin: String, size: CGFloat = 20) { self.pinyin = pinyin; self.size = size }
    public var body: some View {
        let syllables = Pinyin.syllables(of: pinyin)
        HStack(spacing: size * 0.22) {
            ForEach(Array(syllables.enumerated()), id: \.offset) { _, s in
                Text(s)
                    .font(.system(size: size, weight: .semibold, design: .rounded))
                    .foregroundStyle(OBTheme.tone(Pinyin.tone(of: s)))
            }
        }
    }
}

/// Draws a tone's pitch contour on a 5-level grid. `progress` animates the stroke (0...1).
public struct OBToneContour: View {
    let tones: [Tone]
    var progress: CGFloat
    var lineWidth: CGFloat
    var showsGrid: Bool

    public init(_ tone: Tone, progress: CGFloat = 1, lineWidth: CGFloat = 6, showsGrid: Bool = true) {
        self.init(tones: [tone], progress: progress, lineWidth: lineWidth, showsGrid: showsGrid)
    }

    /// Several tones side by side (for two-syllable patterns).
    public init(tones: [Tone], progress: CGFloat = 1, lineWidth: CGFloat = 6, showsGrid: Bool = true) {
        self.tones = tones; self.progress = progress; self.lineWidth = lineWidth; self.showsGrid = showsGrid
    }

    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let inset = lineWidth
            ZStack {
                if showsGrid {
                    ForEach(0..<5, id: \.self) { i in
                        Path { p in
                            let y = inset + (h - 2 * inset) * CGFloat(i) / 4
                            p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: w, y: y))
                        }
                        .stroke(OBTheme.stroke, style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    }
                }
                ForEach(Array(tones.enumerated()), id: \.offset) { i, tone in
                    let segW = w / CGFloat(tones.count)
                    let x0 = segW * CGFloat(i) + segW * 0.12, x1 = segW * CGFloat(i + 1) - segW * 0.12
                    let pts = tone.curve.map { pt in
                        CGPoint(x: x0 + (x1 - x0) * pt.x, y: inset + (h - 2 * inset) * (1 - pt.y))
                    }
                    let local = min(max(progress * CGFloat(tones.count) - CGFloat(i), 0), 1)
                    ContourPath(points: pts, neutral: tone == .neutral)
                        .trim(from: 0, to: local)
                        .stroke(OBTheme.tone(tone), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
                        .shadow(color: OBTheme.tone(tone).opacity(0.6), radius: 8)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private struct ContourPath: Shape {
        let points: [CGPoint]
        let neutral: Bool
        func path(in rect: CGRect) -> Path {
            var p = Path()
            guard let first = points.first else { return p }
            p.move(to: first)
            if points.count == 3 {
                // Smooth dip for the third tone.
                p.addQuadCurve(to: points[2], control: CGPoint(x: points[1].x, y: points[1].y + (points[1].y - (points[0].y + points[2].y) / 2) * 0.9))
            } else {
                for pt in points.dropFirst() { p.addLine(to: pt) }
            }
            return p
        }
    }
}

/// Thin segmented progress bar for the top of the flow.
public struct OBProgressBar: View {
    let value: Double
    public init(_ value: Double) { self.value = value }
    public var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(OBTheme.surfaceHigh)
                Capsule().fill(OBTheme.gradientAccent)
                    .frame(width: max(8, geo.size.width * value))
                    .shadow(color: OBTheme.accent.opacity(0.5), radius: 6)
            }
        }
        .frame(height: 6)
        .animation(OBTheme.spring, value: value)
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int(value * 100)) percent")
    }
}

/// Round speaker button with a pulsing ring while `isSpeaking`.
public struct OBSpeakButton: View {
    let size: CGFloat
    let action: () -> Void
    @State private var pulse = false
    public init(size: CGFloat = 64, action: @escaping () -> Void) { self.size = size; self.action = action }
    public var body: some View {
        Button {
            OBHaptics.soft()
            action()
            pulse = false
            withAnimation(.easeOut(duration: 0.9)) { pulse = true }
        } label: {
            ZStack {
                Circle().stroke(OBTheme.accent.opacity(pulse ? 0 : 0.6), lineWidth: 2)
                    .scaleEffect(pulse ? 1.6 : 1)
                Circle().fill(OBTheme.gradientAccent)
                    .shadow(color: OBTheme.accent.opacity(0.45), radius: 14, y: 6)
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: size * 0.36, weight: .bold))
                    .foregroundStyle(.white)
                    .symbolEffect(.variableColor.iterative, value: pulse)
            }
            .frame(width: size, height: size)
        }
        .buttonStyle(OBPressableStyle())
        .accessibilityLabel("Play audio")
    }
}

/// Standard screen layout: title block on top, content, then a bottom action area.
public struct OBStepScaffold<Content: View, Actions: View>: View {
    let eyebrow: String?
    let title: String
    let subtitle: String?
    @ViewBuilder var content: Content
    @ViewBuilder var actions: Actions

    public init(eyebrow: String? = nil, title: String, subtitle: String? = nil,
                @ViewBuilder content: () -> Content, @ViewBuilder actions: () -> Actions) {
        self.eyebrow = eyebrow; self.title = title; self.subtitle = subtitle
        self.content = content(); self.actions = actions()
    }

    public var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: OBTheme.s5) {
                    VStack(alignment: .leading, spacing: OBTheme.s2) {
                        if let eyebrow {
                            Text(eyebrow.uppercased())
                                .font(OBTheme.caption).tracking(1.2)
                                .foregroundStyle(OBTheme.accent)
                        }
                        Text(title).font(OBTheme.display).foregroundStyle(OBTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        if let subtitle {
                            Text(subtitle).font(OBTheme.body).foregroundStyle(OBTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    content
                }
                .padding(.horizontal, OBTheme.s5)
                .padding(.top, OBTheme.s4)
                .padding(.bottom, OBTheme.s6)
            }
            .scrollIndicators(.hidden)
            VStack(spacing: OBTheme.s2) { actions }
                .padding(.horizontal, OBTheme.s5)
                .padding(.top, OBTheme.s3)
                .padding(.bottom, OBTheme.s4)
                .background(alignment: .top) {
                    LinearGradient(colors: [OBTheme.bg.opacity(0), OBTheme.bg], startPoint: .top, endPoint: .bottom)
                        .frame(height: 28).offset(y: -28).allowsHitTesting(false)
                }
        }
    }
}

/// Full-bleed dark background with a soft accent glow, used behind the whole flow.
public struct OBBackground: View {
    var glow: Color
    public init(glow: Color = OBTheme.accent) { self.glow = glow }
    public var body: some View {
        ZStack {
            OBTheme.bg
            RadialGradient(colors: [glow.opacity(0.22), .clear], center: .top, startRadius: 10, endRadius: 480)
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.6), value: glow)
    }
}
