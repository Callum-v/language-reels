import SwiftUI

// MARK: Button styles

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(duration: 0.25, bounce: 0.3), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.tap() }
            }
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.headline)
            .foregroundStyle(.white)
            .padding(.vertical, Theme.s3)
            .padding(.horizontal, Theme.s5)
            .frame(maxWidth: .infinity)
            .background(Theme.gradientAccent, in: Capsule())
            .shadow(color: Theme.accent.opacity(0.35), radius: 12, y: 6)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(duration: 0.25, bounce: 0.3), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.tap() }
            }
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.headline)
            .foregroundStyle(Theme.textPrimary)
            .padding(.vertical, Theme.s3)
            .padding(.horizontal, Theme.s5)
            .frame(maxWidth: .infinity)
            .background(Theme.surfaceHigh, in: Capsule())
            .overlay(Capsule().stroke(Theme.stroke, lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(duration: 0.25, bounce: 0.3), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.tap() }
            }
    }
}

// MARK: View modifiers

private struct ShimmerModifier: ViewModifier {
    var active: Bool
    @State private var phase: CGFloat = -1

    func body(content: Content) -> some View {
        if active {
            content
                .overlay {
                    GeometryReader { geo in
                        LinearGradient(colors: [.clear, Color.white.opacity(0.18), .clear],
                                       startPoint: .leading, endPoint: .trailing)
                            .frame(width: geo.size.width * 0.6)
                            .offset(x: phase * geo.size.width * 1.6)
                    }
                    .allowsHitTesting(false)
                }
                .clipped()
                .onAppear {
                    withAnimation(.linear(duration: 1.4).repeatForever(autoreverses: false)) {
                        phase = 1
                    }
                }
        } else {
            content
        }
    }
}

extension View {
    func cardStyle() -> some View {
        self
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).stroke(Theme.stroke, lineWidth: 1))
    }

    func glass(cornerRadius: CGFloat = 20) -> some View {
        self
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).stroke(Theme.stroke, lineWidth: 1))
    }

    func shimmer(active: Bool = true) -> some View {
        modifier(ShimmerModifier(active: active))
    }

    func screenBackground() -> some View {
        self.background(Theme.bg.ignoresSafeArea())
    }
}

// MARK: Tone-coloured pinyin

struct ToneText: View {
    let pinyin: String
    let size: CGFloat

    init(pinyin: String, size: CGFloat) {
        self.pinyin = pinyin
        self.size = size
    }

    private static let toneMap: [Character: Int] = {
        var m: [Character: Int] = [:]
        let rows: [(Int, String)] = [
            (1, "āēīōūǖ"), (2, "áéíóúǘ"), (3, "ǎěǐǒǔǚ"), (4, "àèìòùǜ"),
        ]
        for (t, chars) in rows { for c in chars { m[c] = t } }
        return m
    }()

    static func tone(of syllable: Substring) -> Int {
        for c in syllable.lowercased() {
            if let t = toneMap[c] { return t }
        }
        return 5
    }

    var body: some View {
        let syllables = pinyin.split(separator: " ", omittingEmptySubsequences: true)
        var text = Text("")
        for (i, s) in syllables.enumerated() {
            let part = Text(String(s)).foregroundColor(Theme.tone(Self.tone(of: s)))
            text = text + part + (i < syllables.count - 1 ? Text(" ") : Text(""))
        }
        return text
            .font(.system(size: size, weight: .semibold, design: .rounded))
    }
}

// MARK: Empty / loading states

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    init(symbol: String, title: String, message: String,
         actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.symbol = symbol
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    var body: some View {
        VStack(spacing: Theme.s4) {
            ZStack {
                Circle().fill(Theme.accentSoft).frame(width: 96, height: 96)
                Image(systemName: symbol)
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(Theme.gradientAccent)
            }
            Text(title)
                .font(Theme.title)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)
            Text(message)
                .font(Theme.body)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, Theme.s2)
            }
        }
        .padding(Theme.s6)
        .frame(maxWidth: 360)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct SkeletonBlock: View {
    let height: CGFloat
    let radius: CGFloat

    init(height: CGFloat, radius: CGFloat = 12) {
        self.height = height
        self.radius = radius
    }

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(Theme.surfaceHigh)
            .frame(height: height)
            .shimmer()
    }
}
