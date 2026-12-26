import SwiftUI
import PracticeCore

// MARK: - Primary button

/// Full-width gradient capsule used for the main call to action on a screen.
struct PrimaryButton: View {
    let title: String
    let systemImage: String?
    let gradient: LinearGradient
    let action: () -> Void

    init(_ title: String, systemImage: String? = nil, gradient: LinearGradient, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.gradient = gradient
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 16, weight: .bold))
                }
                Text(title)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
            }
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(gradient, in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(
                        LinearGradient(colors: [Color.white.opacity(0.35), Color.white.opacity(0.02)],
                                       startPoint: .top, endPoint: .bottom),
                        lineWidth: 1
                    )
            )
            .shadow(color: Color.black.opacity(0.35), radius: 14, x: 0, y: 8)
            .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
    }
}

// MARK: - Tone contour

/// Smooth curve through Chao pitch values (1...5) using Catmull-Rom splines.
struct ToneContourShape: Shape {
    var contour: [Double]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard !contour.isEmpty else { return path }
        let values = contour.count == 1 ? [contour[0], contour[0]] : contour
        let n = values.count
        let points: [CGPoint] = values.enumerated().map { i, v in
            let x = rect.minX + rect.width * CGFloat(i) / CGFloat(n - 1)
            let clamped = min(5, max(1, v))
            let y = rect.minY + rect.height * CGFloat((5 - clamped) / 4)
            return CGPoint(x: x, y: y)
        }
        path.move(to: points[0])
        if n == 2 {
            path.addLine(to: points[1])
            return path
        }
        for i in 0..<(n - 1) {
            let p0 = points[max(i - 1, 0)]
            let p1 = points[i]
            let p2 = points[i + 1]
            let p3 = points[min(i + 2, n - 1)]
            let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
            let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
            path.addCurve(to: p2, control1: c1, control2: c2)
        }
        return path
    }
}

/// Draws a tone's pitch contour, optionally animating the stroke in on appear.
struct ToneContourView: View {
    let tone: Tone
    let color: Color
    let lineWidth: CGFloat
    let animated: Bool

    @State private var drawn: CGFloat = 0

    init(tone: Tone, color: Color, lineWidth: CGFloat = 3, animated: Bool = true) {
        self.tone = tone
        self.color = color
        self.lineWidth = lineWidth
        self.animated = animated
    }

    var body: some View {
        GeometryReader { geo in
            let inset = lineWidth / 2 + 1
            ToneContourShape(contour: tone.contour)
                .trim(from: 0, to: animated ? drawn : 1)
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
                .frame(width: max(0, geo.size.width - inset * 2), height: max(0, geo.size.height - inset * 2))
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
                .shadow(color: color.opacity(0.5), radius: lineWidth, x: 0, y: 0)
        }
        .onAppear {
            guard animated else { return }
            drawn = 0
            withAnimation(.easeOut(duration: 0.6).delay(0.1)) { drawn = 1 }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Progress bar

/// Thin capsule progress bar with an animated gradient fill.
struct PracticeProgressBar: View {
    let progress: Double
    let gradient: LinearGradient

    init(progress: Double, gradient: LinearGradient) {
        self.progress = progress
        self.gradient = gradient
    }

    private var clamped: Double { min(1, max(0, progress)) }

    var body: some View {
        GeometryReader { geo in
            let height = geo.size.height
            let width = clamped <= 0 ? 0 : max(height, geo.size.width * CGFloat(clamped))
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.10))
                Capsule()
                    .fill(gradient)
                    .frame(width: width)
                    .overlay(alignment: .top) {
                        Capsule()
                            .fill(Color.white.opacity(0.35))
                            .frame(width: max(0, width - height), height: max(1, height * 0.25))
                            .offset(y: height * 0.15)
                    }
            }
        }
        .frame(height: 10)
        .animation(PracticeTheme.spring, value: clamped)
        .accessibilityElement()
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int((clamped * 100).rounded())) percent")
    }
}

// MARK: - Combo badge

/// Flame + "×N", shown once the combo reaches 3.
struct ComboBadge: View {
    let combo: Int

    init(combo: Int) {
        self.combo = combo
    }

    var body: some View {
        ZStack {
            if combo >= 3 {
                HStack(spacing: 3) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(
                            LinearGradient(colors: [Color.yellow, Color.orange, Color.red],
                                           startPoint: .top, endPoint: .bottom)
                        )
                    Text("×\(combo)")
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Color.white)
                        .contentTransition(.numericText(value: Double(combo)))
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.orange.opacity(0.22)))
                .overlay(Capsule().strokeBorder(Color.orange.opacity(0.45), lineWidth: 1))
                .transition(.scale(scale: 0.3).combined(with: .opacity))
                .accessibilityLabel("Combo \(combo)")
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.5), value: combo)
    }
}

// MARK: - Play audio button

/// Expanding ring shown behind the play button while audio plays.
private struct PulseRing: View {
    let delay: Double
    @State private var expanded = false

    var body: some View {
        Circle()
            .strokeBorder(Color.white.opacity(0.55), lineWidth: 2)
            .scaleEffect(expanded ? 1.55 : 1)
            .opacity(expanded ? 0 : 0.8)
            .onAppear {
                withAnimation(.easeOut(duration: 1.3).repeatForever(autoreverses: false).delay(delay)) {
                    expanded = true
                }
            }
    }
}

/// Big circular button that plays the question audio.
struct PlayAudioButton: View {
    let size: CGFloat
    let gradient: LinearGradient
    let isPlaying: Bool
    let action: () -> Void

    init(size: CGFloat = 120, gradient: LinearGradient, isPlaying: Bool, action: @escaping () -> Void) {
        self.size = size
        self.gradient = gradient
        self.isPlaying = isPlaying
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                if isPlaying {
                    PulseRing(delay: 0)
                    PulseRing(delay: 0.45)
                }
                Circle()
                    .fill(gradient)
                    .overlay(
                        Circle().strokeBorder(
                            LinearGradient(colors: [Color.white.opacity(0.45), Color.white.opacity(0.0)],
                                           startPoint: .top, endPoint: .bottom),
                            lineWidth: 1.5
                        )
                    )
                    .shadow(color: Color.black.opacity(0.4), radius: 18, x: 0, y: 10)
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: size * 0.34, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .symbolEffect(.variableColor.iterative, isActive: isPlaying)
            }
            .frame(width: size, height: size)
            .scaleEffect(isPlaying ? 1.04 : 1)
            .animation(PracticeTheme.spring, value: isPlaying)
            .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("Play audio")
    }
}

// MARK: - Choice button

/// Horizontal shake driven by an incrementing counter.
struct ShakeEffect: GeometryEffect {
    var travel: CGFloat = 9
    var shakes: CGFloat = 3
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: travel * sin(animatableData * .pi * shakes * 2), y: 0))
    }
}

/// A multiple-choice answer.
struct ChoiceButton: View {
    enum ChoiceState: Equatable {
        case idle, selectedCorrect, selectedWrong, revealedCorrect, dimmed
    }

    let choice: Choice
    let state: ChoiceState
    let showsTone: Bool
    let action: () -> Void

    @State private var shakes: CGFloat = 0

    init(choice: Choice, state: ChoiceState, showsTone: Bool = false, action: @escaping () -> Void) {
        self.choice = choice
        self.state = state
        self.showsTone = showsTone
        self.action = action
    }

    private var tone: Tone? {
        guard showsTone, let n = Int(choice.id) else { return nil }
        return Tone(rawValue: n)
    }

    private var isHanziLabel: Bool { ChoiceButton.containsHanzi(choice.label) }

    static func containsHanzi(_ text: String) -> Bool {
        text.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) || (0x3400...0x4DBF).contains($0.value) }
    }

    private var tint: Color? {
        switch state {
        case .selectedCorrect, .revealedCorrect: return PracticeTheme.correct
        case .selectedWrong: return PracticeTheme.wrong
        case .idle, .dimmed: return nil
        }
    }

    private var statusSymbol: String? {
        switch state {
        case .selectedCorrect, .revealedCorrect: return "checkmark.circle.fill"
        case .selectedWrong: return "xmark.circle.fill"
        case .idle, .dimmed: return nil
        }
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                if let tone {
                    ToneContourView(tone: tone, color: PracticeTheme.color(tone), lineWidth: 3)
                        .frame(width: 44, height: 22)
                }
                Text(choice.label)
                    .font(labelFont)
                    .foregroundStyle(PracticeTheme.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.6)
                if let detail = choice.detail, !detail.isEmpty {
                    Text(detail)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(PracticeTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, tone != nil ? 14 : 16)
            .frame(maxWidth: .infinity, minHeight: minHeight)
            .background(background)
            .overlay(alignment: .topTrailing) {
                if let statusSymbol, let tint {
                    Image(systemName: statusSymbol)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(tint)
                        .padding(8)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .opacity(state == .dimmed ? 0.4 : 1)
            .scaleEffect(state == .selectedCorrect ? 1.03 : 1)
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .modifier(ShakeEffect(animatableData: shakes))
        .animation(PracticeTheme.spring, value: state)
        .onChange(of: state) { _, newValue in
            if newValue == .selectedWrong {
                withAnimation(.linear(duration: 0.42)) { shakes += 1 }
            }
        }
        .accessibilityLabel(accessibilityText)
    }

    private var labelFont: Font {
        if isHanziLabel { return .system(size: 30, weight: .semibold, design: .serif) }
        if tone != nil { return .system(size: 26, weight: .bold, design: .rounded) }
        return .system(size: 17, weight: .semibold, design: .rounded)
    }

    private var minHeight: CGFloat { (tone != nil || isHanziLabel) ? 96 : 58 }

    private var background: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return shape
            .fill(.ultraThinMaterial)
            .overlay(shape.fill(tint.map { $0.opacity(0.20) } ?? PracticeTheme.surface))
            .overlay(shape.strokeBorder(tint ?? PracticeTheme.surfaceStroke, lineWidth: tint == nil ? 1 : 2))
            .shadow(color: (tint ?? Color.clear).opacity(0.45), radius: 12, x: 0, y: 0)
    }

    private var accessibilityText: String {
        var parts = [choice.label]
        if let detail = choice.detail { parts.append(detail) }
        switch state {
        case .selectedCorrect, .revealedCorrect: parts.append("correct")
        case .selectedWrong: parts.append("wrong")
        case .idle, .dimmed: break
        }
        return parts.joined(separator: ", ")
    }
}
