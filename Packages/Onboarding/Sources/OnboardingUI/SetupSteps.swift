import SwiftUI
import OnboardingCore

// MARK: - Shared helpers (file-private, prefixed `Setup` to avoid clashes)

/// Staggered fade + rise used for entrance animations. Reduce Motion: fade only.
private struct SetupEntrance: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let appeared: Bool
    let delay: Double

    func body(content: Content) -> some View {
        content
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared || reduceMotion ? 0 : 18)
            .animation(reduceMotion ? .easeOut(duration: 0.2) : OBTheme.spring.delay(delay), value: appeared)
    }
}

private extension View {
    func setupEntrance(_ appeared: Bool, delay: Double = 0) -> some View {
        modifier(SetupEntrance(appeared: appeared, delay: delay))
    }
}

/// Blur + scale + opacity, used for the cycling hero glyphs.
private struct SetupBlurScale: ViewModifier {
    let blur: CGFloat
    let scale: CGFloat
    let opacity: Double

    func body(content: Content) -> some View {
        content.blur(radius: blur).scaleEffect(scale).opacity(opacity)
    }
}

private enum SetupTransitions {
    static let identity = SetupBlurScale(blur: 0, scale: 1, opacity: 1)

    static let glyph: AnyTransition = .asymmetric(
        insertion: .modifier(active: SetupBlurScale(blur: 18, scale: 0.7, opacity: 0), identity: identity),
        removal: .modifier(active: SetupBlurScale(blur: 14, scale: 1.25, opacity: 0), identity: identity))

    static let reply: AnyTransition = .asymmetric(
        insertion: .modifier(active: SetupBlurScale(blur: 8, scale: 0.96, opacity: 0), identity: identity)
            .combined(with: .move(edge: .bottom)),
        removal: .modifier(active: SetupBlurScale(blur: 8, scale: 0.98, opacity: 0), identity: identity))
}

/// Deterministic pseudo-random value in 0..<1 for index-based layouts (no RNG state, stable across renders).
private func setupNoise(_ i: Int, _ salt: Double) -> Double {
    let v = sin(Double(i) * 12.9898 + salt * 78.233) * 43758.5453
    return v - floor(v)
}

private func setupDuration(_ seconds: Double) -> String {
    let s = max(0, Int(seconds.rounded()))
    return String(format: "%d:%02d", s / 60, s % 60)
}

// MARK: - 1. Welcome

struct WelcomeStep: View {
    @Bindable var model: OnboardingModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false
    @State private var glyphIndex = 0
    @State private var breathe = false

    private static let glyphs: [(hanzi: String, pinyin: String, english: String)] = [
        ("你好", "nǐ hǎo", "hello"),
        ("学", "xué", "learn"),
        ("中文", "zhōng wén", "Chinese"),
    ]

    var body: some View {
        let glyph = Self.glyphs[glyphIndex]
        ZStack {
            SetupPinyinParticles(animated: !reduceMotion)
                .opacity(appeared ? 1 : 0)
                .animation(.easeOut(duration: 1.2), value: appeared)

            VStack(spacing: 0) {
                Spacer(minLength: OBTheme.s6)

                // Hero glyph
                ZStack {
                    Circle()
                        .fill(RadialGradient(colors: [OBTheme.accent.opacity(0.35), .clear],
                                             center: .center, startRadius: 4, endRadius: 150))
                        .frame(width: 300, height: 300)
                        .scaleEffect(breathe ? 1.08 : 0.94)
                        .animation(reduceMotion ? nil : .easeInOut(duration: 3.2).repeatForever(autoreverses: true),
                                   value: breathe)

                    Circle()
                        .stroke(OBTheme.stroke, lineWidth: 1)
                        .frame(width: 220, height: 220)
                    Circle()
                        .stroke(OBTheme.stroke.opacity(0.5), lineWidth: 1)
                        .frame(width: 280, height: 280)

                    VStack(spacing: OBTheme.s3) {
                        Text(glyph.hanzi)
                            .font(OBTheme.hanzi(glyph.hanzi.count > 1 ? 104 : 128))
                            .foregroundStyle(LinearGradient(colors: [.white, .white.opacity(0.78)],
                                                            startPoint: .top, endPoint: .bottom))
                            .shadow(color: OBTheme.accent.opacity(0.55), radius: 24)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                        OBToneText(glyph.pinyin, size: 22)
                    }
                    .id(glyphIndex)
                    .transition(reduceMotion ? .opacity : SetupTransitions.glyph)
                }
                .frame(height: 300)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(glyph.hanzi), \(glyph.pinyin), \(glyph.english)")
                .scaleEffect(appeared || reduceMotion ? 1 : 0.8)
                .opacity(appeared ? 1 : 0)
                .blur(radius: appeared || reduceMotion ? 0 : 16)
                .animation(reduceMotion ? .easeOut(duration: 0.3) : .spring(duration: 0.9, bounce: 0.3), value: appeared)

                Spacer(minLength: OBTheme.s5)

                VStack(spacing: OBTheme.s3) {
                    Text("Learn Mandarin\nby scrolling")
                        .font(OBTheme.display)
                        .foregroundStyle(OBTheme.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .setupEntrance(appeared, delay: 0.25)

                    Text("Real clips. Every word tappable. No Chinese needed.")
                        .font(OBTheme.body)
                        .foregroundStyle(OBTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .setupEntrance(appeared, delay: 0.35)

                    HStack(spacing: OBTheme.s4) {
                        SetupFeaturePill(symbol: "play.rectangle.fill", text: "Real clips")
                        SetupFeaturePill(symbol: "hand.tap.fill", text: "Tap words")
                        SetupFeaturePill(symbol: "waveform", text: "Hear tones")
                    }
                    .padding(.top, OBTheme.s2)
                    .setupEntrance(appeared, delay: 0.45)
                }
                .padding(.horizontal, OBTheme.s5)

                Spacer(minLength: OBTheme.s5)

                VStack(spacing: OBTheme.s2) {
                    Button("Get started") { model.next() }
                        .buttonStyle(OBPrimaryButtonStyle())
                    Text("Takes about 3 minutes")
                        .font(OBTheme.caption)
                        .foregroundStyle(OBTheme.textTertiary)
                }
                .padding(.horizontal, OBTheme.s5)
                .padding(.bottom, OBTheme.s4)
                .setupEntrance(appeared, delay: 0.55)
            }
        }
        .onAppear {
            appeared = true
            breathe = true
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2.6))
                if Task.isCancelled { break }
                withAnimation(reduceMotion ? .easeInOut(duration: 0.4) : .spring(duration: 0.75, bounce: 0.25)) {
                    glyphIndex = (glyphIndex + 1) % Self.glyphs.count
                }
            }
        }
    }
}

private struct SetupFeaturePill: View {
    let symbol: String
    let text: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(OBTheme.accent)
                .accessibilityHidden(true)
            Text(text)
                .font(OBTheme.caption)
                .foregroundStyle(OBTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }
}

/// A dozen faint tone-coloured pinyin syllables drifting in the background.
private struct SetupPinyinParticles: View {
    let animated: Bool

    private static let items: [(text: String, tone: Tone, x: CGFloat, y: CGFloat, size: CGFloat)] = [
        ("mā", .first, 0.12, 0.08, 22), ("má", .second, 0.84, 0.10, 18),
        ("mǎ", .third, 0.08, 0.30, 16), ("mà", .fourth, 0.90, 0.28, 24),
        ("nǐ", .third, 0.20, 0.50, 18), ("hǎo", .third, 0.82, 0.48, 20),
        ("xué", .second, 0.10, 0.66, 15), ("zhōng", .first, 0.78, 0.64, 17),
        ("wén", .second, 0.30, 0.04, 14), ("shì", .fourth, 0.66, 0.03, 16),
        ("ma", .neutral, 0.50, 0.40, 13), ("ài", .fourth, 0.92, 0.80, 15),
    ]

    var body: some View {
        GeometryReader { geo in
            ForEach(Array(Self.items.enumerated()), id: \.offset) { i, item in
                SetupParticle(text: item.text, color: OBTheme.tone(item.tone), size: item.size,
                              point: CGPoint(x: geo.size.width * item.x, y: geo.size.height * item.y),
                              drift: 10 + CGFloat(setupNoise(i, 1)) * 16,
                              duration: 3.5 + setupNoise(i, 2) * 3,
                              animated: animated)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct SetupParticle: View {
    let text: String
    let color: Color
    let size: CGFloat
    let point: CGPoint
    let drift: CGFloat
    let duration: Double
    let animated: Bool
    @State private var up = false

    var body: some View {
        Text(text)
            .font(.system(size: size, weight: .semibold, design: .rounded))
            .foregroundStyle(color.opacity(0.28))
            .blur(radius: size < 16 ? 0.8 : 0)
            .position(point)
            .offset(x: up ? drift * 0.3 : 0, y: up ? -drift : drift)
            // Scoped animation so repeatForever never leaks into the step transition.
            .animation(animated ? .easeInOut(duration: duration).repeatForever(autoreverses: true) : nil, value: up)
            .onAppear { if animated { up = true } }
    }
}

// MARK: - 2. Placement

struct PlacementStep: View {
    @Bindable var model: OnboardingModel
    @State private var appeared = false

    private var skipsPrimerByDefault: Bool {
        guard let p = model.flow.placement else { return false }
        return !p.runsPrimer
    }

    private var primerAnyway: Binding<Bool> {
        Binding(
            get: { model.flow.wantsPrimer == true },
            set: { on in
                OBHaptics.select()
                withAnimation(OBTheme.spring) { model.flow.wantsPrimer = on ? true : nil }
            })
    }

    var body: some View {
        OBStepScaffold(eyebrow: "About you", title: "How much Chinese do you know?",
                       subtitle: "We'll start your feed at the right level.") {
            VStack(spacing: OBTheme.s3) {
                ForEach(Array(Placement.allCases.enumerated()), id: \.element) { i, placement in
                    OBChoiceCard(symbol: placement.symbol, title: placement.title, subtitle: placement.subtitle,
                                 selected: model.flow.placement == placement,
                                 action: {
                                     if model.flow.placement != placement { model.flow.wantsPrimer = nil }
                                     model.flow.placement = placement
                                 })
                    .setupEntrance(appeared, delay: 0.05 + Double(i) * 0.06)
                }

                if skipsPrimerByDefault {
                    SetupPrimerNote(isOn: primerAnyway)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .animation(OBTheme.spring, value: skipsPrimerByDefault)
        } actions: {
            Button("Continue") { model.next() }
                .buttonStyle(OBPrimaryButtonStyle())
                .disabled(!model.flow.canAdvance)
        }
        .onAppear { appeared = true }
    }
}

private struct SetupPrimerNote: View {
    @Binding var isOn: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: OBTheme.s3) {
            HStack(alignment: .top, spacing: OBTheme.s3) {
                Image(systemName: "forward.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(OBTheme.gold)
                    .frame(width: 28, height: 28)
                    .background(OBTheme.gold.opacity(0.15), in: Circle())
                    .accessibilityHidden(true)
                Text("Nice. We'll skip the pinyin and tone lessons and take you straight to your first words.")
                    .font(OBTheme.caption)
                    .foregroundStyle(OBTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider().overlay(OBTheme.stroke)
            Toggle(isOn: $isOn) {
                Text("Show me the pinyin basics anyway")
                    .font(OBTheme.body.weight(.medium))
                    .foregroundStyle(OBTheme.textPrimary)
            }
            .tint(OBTheme.accent)
        }
        .padding(OBTheme.s4)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(OBTheme.stroke, lineWidth: 1))
    }
}

// MARK: - 3. Motivation

struct MotivationStep: View {
    @Bindable var model: OnboardingModel
    @State private var appeared = false
    @State private var lastPicked: Motivation?

    var body: some View {
        OBStepScaffold(eyebrow: "Your why", title: "Why are you learning?", subtitle: "Pick all that apply.") {
            VStack(spacing: OBTheme.s3) {
                ForEach(Array(Motivation.allCases.enumerated()), id: \.element) { i, motivation in
                    OBChoiceCard(symbol: motivation.symbol, title: motivation.title,
                                 selected: model.flow.motivations.contains(motivation),
                                 multiSelect: true,
                                 action: { toggle(motivation) })
                    .setupEntrance(appeared, delay: 0.05 + Double(i) * 0.05)
                }

                if let m = lastPicked {
                    SetupReplyCard(motivation: m)
                        .id(m)
                        .transition(SetupTransitions.reply)
                        .padding(.top, OBTheme.s2)
                }
            }
            .animation(OBTheme.spring, value: lastPicked)
        } actions: {
            Button("Continue") { model.next() }
                .buttonStyle(OBPrimaryButtonStyle())
                .disabled(!model.flow.canAdvance)
        }
        .onAppear {
            appeared = true
            if lastPicked == nil { lastPicked = Motivation.allCases.last(where: model.flow.motivations.contains) }
        }
    }

    private func toggle(_ m: Motivation) {
        let wasOn = model.flow.motivations.contains(m)
        model.flow.toggle(m)
        if !wasOn {
            lastPicked = m
        } else if lastPicked == m {
            lastPicked = Motivation.allCases.last(where: model.flow.motivations.contains)
        }
    }
}

private struct SetupReplyCard: View {
    let motivation: Motivation

    var body: some View {
        HStack(alignment: .top, spacing: OBTheme.s3) {
            Image(systemName: motivation.symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(OBTheme.gradientAccent, in: Circle())
                .accessibilityHidden(true)
            Text(motivation.reply)
                .font(OBTheme.body.weight(.medium))
                .foregroundStyle(OBTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(OBTheme.s4)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: OBTheme.radius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: OBTheme.radius, style: .continuous)
            .stroke(LinearGradient(colors: [.white.opacity(0.22), .white.opacity(0.04)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))
        .shadow(color: OBTheme.accent.opacity(0.18), radius: 20, y: 8)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 4. Daily goal

struct DailyGoalStep: View {
    @Bindable var model: OnboardingModel
    @State private var appeared = false

    private var goal: DailyGoal { model.flow.dailyGoal ?? .recommended }

    var body: some View {
        OBStepScaffold(eyebrow: "Your pace", title: "Set a daily goal",
                       subtitle: "Earn XP for watching clips, tapping words and reviewing. Change it anytime.") {
            VStack(spacing: OBTheme.s3) {
                ForEach(Array(DailyGoal.allCases.enumerated()), id: \.element) { i, g in
                    OBChoiceCard(title: "\(g.minutes) min · \(g.title)", subtitle: g.subtitle,
                                 selected: model.flow.dailyGoal == g,
                                 action: { model.flow.dailyGoal = g }) {
                        VStack(alignment: .trailing, spacing: 4) {
                            if g == DailyGoal.recommended {
                                Text("Popular")
                                    .font(.system(.caption2, design: .rounded, weight: .bold))
                                    .foregroundStyle(OBTheme.bg)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(OBTheme.gradientGold, in: Capsule())
                            }
                            Text("\(g.xp) XP")
                                .font(OBTheme.caption.weight(.bold))
                                .foregroundStyle(OBTheme.gold)
                                .monospacedDigit()
                        }
                    }
                    .setupEntrance(appeared, delay: 0.05 + Double(i) * 0.06)
                }

                SetupProjectionCard(goal: goal)
                    .padding(.top, OBTheme.s2)
                    .setupEntrance(appeared, delay: 0.35)
            }
        } actions: {
            Button("Continue") { model.next() }
                .buttonStyle(OBPrimaryButtonStyle())
                .disabled(!model.flow.canAdvance)
        }
        .onAppear {
            if model.flow.dailyGoal == nil { model.flow.dailyGoal = DailyGoal.recommended }
            appeared = true
        }
    }
}

private struct SetupProjectionCard: View {
    let goal: DailyGoal

    var body: some View {
        let words = goal.wordsPerMonthEstimate
        HStack(spacing: OBTheme.s4) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(OBTheme.gold)
                .frame(width: 46, height: 46)
                .background(OBTheme.gold.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("At this pace")
                    .font(OBTheme.caption)
                    .foregroundStyle(OBTheme.textSecondary)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("~\(words)")
                        .font(.system(.title, design: .rounded, weight: .bold))
                        .foregroundStyle(OBTheme.gradientGold)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(words)))
                    Text("words in your first month")
                        .font(OBTheme.body.weight(.medium))
                        .foregroundStyle(OBTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("\(goal.minutes) min a day · \(goal.xp) XP goal")
                    .font(OBTheme.caption)
                    .foregroundStyle(OBTheme.textTertiary)
                    .contentTransition(.numericText())
            }
            Spacer(minLength: 0)
        }
        .padding(OBTheme.s4)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: OBTheme.radius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: OBTheme.radius, style: .continuous)
            .stroke(OBTheme.gold.opacity(0.25), lineWidth: 1))
        .animation(OBTheme.spring, value: goal)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 5. Handoff

struct HandoffStep: View {
    @Bindable var model: OnboardingModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        let score = model.flow.toneScore
        let pick = model.firstReel
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: OBTheme.s5) {
                        SetupSeal(appeared: appeared, animated: !reduceMotion)
                            .padding(.top, OBTheme.s6)

                        VStack(spacing: OBTheme.s2) {
                            Text("You're ready.")
                                .font(OBTheme.display)
                                .foregroundStyle(OBTheme.textPrimary)
                            Text(score.answered > 0 ? score.verdict : "Your feed is tuned to your level.")
                                .font(OBTheme.body)
                                .foregroundStyle(OBTheme.textSecondary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .setupEntrance(appeared, delay: 0.2)

                        summaryChips(score: score)
                            .setupEntrance(appeared, delay: 0.3)

                        Group {
                            if let pick {
                                SetupFirstReelCard(pick: pick) { model.finish(.watchFirstReel) }
                            } else {
                                SetupFeedReadyCard { model.finish(.watchFirstReel) }
                            }
                        }
                        .setupEntrance(appeared, delay: 0.42)

                        HStack(alignment: .top, spacing: OBTheme.s2) {
                            Image(systemName: "lightbulb.fill")
                                .foregroundStyle(OBTheme.gold)
                                .accessibilityHidden(true)
                            Text("Tip: tap any word in a reel to hear it and save it.")
                                .foregroundStyle(OBTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .font(OBTheme.caption)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .setupEntrance(appeared, delay: 0.52)
                    }
                    .padding(.horizontal, OBTheme.s5)
                    .padding(.bottom, OBTheme.s6)
                }
                .scrollIndicators(.hidden)

                VStack(spacing: OBTheme.s1) {
                    Button {
                        model.finish(.watchFirstReel)
                    } label: {
                        Label("Watch your first reel", systemImage: "play.fill")
                    }
                    .buttonStyle(OBPrimaryButtonStyle())
                    Button("Look around first") { model.finish(.browseFeed) }
                        .buttonStyle(OBGhostButtonStyle())
                }
                .padding(.horizontal, OBTheme.s5)
                .padding(.top, OBTheme.s3)
                .padding(.bottom, OBTheme.s3)
                .setupEntrance(appeared, delay: 0.6)
            }

            if !reduceMotion {
                SetupConfetti()
                    .frame(height: 260)
                    .padding(.top, 60)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .onAppear {
            appeared = true
            OBHaptics.success()
        }
    }

    @ViewBuilder
    private func summaryChips(score: QuizScore) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: OBTheme.s2) { chipViews(score: score) }
            VStack(spacing: OBTheme.s2) { chipViews(score: score) }
        }
    }

    @ViewBuilder
    private func chipViews(score: QuizScore) -> some View {
        let words = model.flow.keptWords.count
        let goal = model.flow.dailyGoal ?? .recommended
        SetupStatChip(symbol: "rectangle.stack.fill", value: "\(words)", label: words == 1 ? "word saved" : "words saved",
                      tint: OBTheme.accent)
        SetupStatChip(symbol: "flame.fill", value: "\(goal.minutes) min", label: "daily goal", tint: OBTheme.gold)
        if score.answered > 0 {
            SetupStatChip(symbol: "ear.fill", value: "\(score.correct)/\(score.answered)", label: "tone ear",
                          tint: OBTheme.tone(.third))
        }
    }
}

private struct SetupStatChip: View {
    let symbol: String
    let value: String
    let label: String
    let tint: Color

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(value)
                .font(OBTheme.headline)
                .foregroundStyle(OBTheme.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
            Text(label)
                .font(OBTheme.caption)
                .foregroundStyle(OBTheme.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, OBTheme.s3)
        .padding(.horizontal, OBTheme.s2)
        .background(OBTheme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(OBTheme.stroke, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

/// Gold medallion that springs in on the handoff screen.
private struct SetupSeal: View {
    let appeared: Bool
    let animated: Bool
    @State private var ring = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(OBTheme.gold.opacity(ring ? 0 : 0.5), lineWidth: 2)
                .frame(width: 104, height: 104)
                .scaleEffect(ring ? 1.7 : 1)
                .animation(animated ? .easeOut(duration: 1.6).repeatForever(autoreverses: false) : nil, value: ring)
            Circle()
                .fill(OBTheme.gradientGold)
                .frame(width: 104, height: 104)
                .shadow(color: OBTheme.gold.opacity(0.5), radius: 26, y: 8)
            Text("好")
                .font(OBTheme.hanzi(52))
                .foregroundStyle(OBTheme.bg.opacity(0.85))
        }
        .scaleEffect(appeared ? 1 : 0.3)
        .opacity(appeared ? 1 : 0)
        .rotationEffect(.degrees(appeared || !animated ? 0 : -25))
        .animation(animated ? .spring(duration: 0.7, bounce: 0.45) : .easeOut(duration: 0.25), value: appeared)
        .onAppear { if animated { ring = true } }
        .accessibilityHidden(true)
    }
}

/// One-shot burst of tone-coloured confetti from the top centre.
private struct SetupConfetti: View {
    @State private var burst = false
    private static let colors: [Color] = Tone.full.map(OBTheme.tone) + [OBTheme.gold, OBTheme.accent]

    var body: some View {
        GeometryReader { geo in
            let origin = CGPoint(x: geo.size.width / 2, y: 40)
            ZStack {
                ForEach(0..<40, id: \.self) { i in
                    let angle = setupNoise(i, 3) * 2 * .pi
                    let distance = 90 + setupNoise(i, 4) * 150
                    let dx = cos(angle) * distance
                    let dy = sin(angle) * distance * 0.8 + 70 // a little gravity
                    let w = 5 + setupNoise(i, 5) * 5
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(Self.colors[i % Self.colors.count])
                        .frame(width: w, height: w * 1.8)
                        .rotationEffect(.degrees(burst ? (setupNoise(i, 6) - 0.5) * 720 : 0))
                        .position(origin)
                        .offset(x: burst ? dx : 0, y: burst ? dy : 0)
                        .scaleEffect(burst ? 1 : 0.2)
                        .animation(.easeOut(duration: 1.1 + setupNoise(i, 7) * 0.5), value: burst)
                        .opacity(burst ? 0 : 1)
                        .animation(.easeIn(duration: 0.6).delay(0.8 + setupNoise(i, 8) * 0.4), value: burst)
                }
            }
        }
        .onAppear { burst = true }
    }
}

private struct SetupFirstReelCard: View {
    let pick: FirstReelPick
    let play: () -> Void

    var body: some View {
        let n = pick.familiarWords.count
        VStack(alignment: .leading, spacing: OBTheme.s4) {
            HStack(spacing: OBTheme.s4) {
                // Thumbnail placeholder with a play glyph
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(LinearGradient(colors: [OBTheme.accent.opacity(0.85), OBTheme.tone(.fourth).opacity(0.7)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                    Image(systemName: "play.fill")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(.white)
                        .shadow(radius: 6)
                }
                .frame(width: 64, height: 84)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text("YOUR FIRST REEL")
                        .font(OBTheme.caption).tracking(1.1)
                        .foregroundStyle(OBTheme.gold)
                    Text(pick.clip.title)
                        .font(OBTheme.headline)
                        .foregroundStyle(OBTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        Label(setupDuration(pick.clip.duration), systemImage: "clock")
                        if let level = pick.clip.level {
                            Text("·")
                            Text("Level \(level)")
                        }
                    }
                    .font(OBTheme.caption)
                    .foregroundStyle(OBTheme.textSecondary)
                }
                Spacer(minLength: 0)
                Button(action: play) {
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 36))
                        .foregroundStyle(OBTheme.gradientGold)
                }
                .buttonStyle(OBPressableStyle())
                .accessibilityLabel("Watch \(pick.clip.title)")
            }

            if n > 0 {
                VStack(alignment: .leading, spacing: OBTheme.s2) {
                    Text(n == 1 ? "You already know 1 word in this clip" : "You already know \(n) words in this clip")
                        .font(OBTheme.caption)
                        .foregroundStyle(OBTheme.textSecondary)
                    ScrollView(.horizontal) {
                        HStack(spacing: OBTheme.s2) {
                            ForEach(pick.familiarWords, id: \.self) { word in
                                SetupHanziChip(hanzi: word)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
            } else {
                Text("Short and beginner friendly. A perfect first watch.")
                    .font(OBTheme.caption)
                    .foregroundStyle(OBTheme.textSecondary)
            }
        }
        .padding(OBTheme.s4)
        .background(OBTheme.surface, in: RoundedRectangle(cornerRadius: OBTheme.radius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: OBTheme.radius, style: .continuous)
            .stroke(LinearGradient(colors: [OBTheme.gold.opacity(0.6), OBTheme.gold.opacity(0.08)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))
        .shadow(color: OBTheme.gold.opacity(0.15), radius: 24, y: 10)
        // Whole card plays; the hanzi chips and play button (real Buttons) take precedence over this gesture.
        .contentShape(RoundedRectangle(cornerRadius: OBTheme.radius, style: .continuous))
        .onTapGesture(perform: play)
    }
}

private struct SetupHanziChip: View {
    let hanzi: String
    @State private var tapped = 0

    var body: some View {
        Button {
            OBHaptics.soft()
            OBSpeaker.shared.speak(hanzi)
            tapped += 1
        } label: {
            HStack(spacing: 5) {
                Text(hanzi)
                    .font(OBTheme.hanzi(20))
                    .foregroundStyle(OBTheme.textPrimary)
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(OBTheme.accent)
                    .symbolEffect(.bounce, value: tapped)
            }
            .padding(.horizontal, OBTheme.s3)
            .padding(.vertical, OBTheme.s2)
            .background(OBTheme.surfaceHigh, in: Capsule())
            .overlay(Capsule().stroke(OBTheme.stroke, lineWidth: 1))
        }
        .buttonStyle(OBPressableStyle())
        .accessibilityLabel(hanzi)
        .accessibilityHint("Plays the word")
    }
}

private struct SetupFeedReadyCard: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: OBTheme.s4) {
                Image(systemName: "sparkles.rectangle.stack.fill")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(OBTheme.gradientAccent, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Your feed is ready")
                        .font(OBTheme.headline)
                        .foregroundStyle(OBTheme.textPrimary)
                    Text("Beginner clips picked for your level.")
                        .font(OBTheme.caption)
                        .foregroundStyle(OBTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "play.circle.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(OBTheme.gradientGold)
                    .accessibilityHidden(true)
            }
            .padding(OBTheme.s4)
            .background(OBTheme.surface, in: RoundedRectangle(cornerRadius: OBTheme.radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: OBTheme.radius, style: .continuous)
                .stroke(OBTheme.gold.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(OBPressableStyle())
        .accessibilityHint("Opens your feed")
    }
}

// MARK: - Previews

#Preview("Welcome") {
    ZStack {
        OBBackground()
        WelcomeStep(model: .preview(at: .welcome))
    }
    .preferredColorScheme(.dark)
}

#Preview("Placement") {
    OnboardingView(model: .preview(at: .placement))
}

#Preview("Motivation") {
    OnboardingView(model: .preview(at: .motivation))
}

#Preview("Daily goal") {
    OnboardingView(model: .preview(at: .dailyGoal))
}

#Preview("Handoff") {
    ZStack {
        OBBackground(glow: OBTheme.gold)
        HandoffStep(model: .preview(at: .handoff))
    }
    .preferredColorScheme(.dark)
}
