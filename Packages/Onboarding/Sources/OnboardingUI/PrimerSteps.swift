import SwiftUI
import OnboardingCore

// MARK: - 1. Pinyin intro

/// "Every syllable has 3 parts": interactive anatomy of hǎo, then the letters that trick English speakers.
@MainActor
struct PinyinIntroStep: View {
    @Bindable var model: OnboardingModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 0 = nothing, 1...3 = blocks dropped in, 4 = assembled into the syllable.
    @State private var phase = 0
    @State private var assembleTask: Task<Void, Never>?
    @State private var replays = 0

    var body: some View {
        OBStepScaffold(eyebrow: "Lesson 1 · Pinyin", title: "Every syllable has 3 parts") {
            anatomyStage
                .primerAppear(0)

            Text(PinyinPrimer.intro)
                .font(OBTheme.body)
                .foregroundStyle(OBTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .primerAppear(1)

            trickySection
                .primerAppear(2)
        } actions: {
            Button("Continue") {
                OBSpeaker.shared.stop()
                model.next()
            }
            .buttonStyle(OBPrimaryButtonStyle())
        }
        .onAppear { assemble(speak: false) }
        .onDisappear { assembleTask?.cancel() }
    }

    // MARK: Anatomy

    private var anatomyStage: some View {
        let a = PinyinPrimer.anatomy
        let toneColor = OBTheme.tone(a.tone)
        return VStack(spacing: OBTheme.s4) {
            HStack(alignment: .top, spacing: 6) {
                PrimerAnatomyBlock(label: "start", tint: OBTheme.gold, shown: phase >= 1, merged: phase >= 4) {
                    Text(a.initial).font(.system(size: 36, weight: .bold, design: .rounded))
                }
                plusSign(shown: phase >= 2)
                PrimerAnatomyBlock(label: "end", tint: OBTheme.textPrimary, shown: phase >= 2, merged: phase >= 4) {
                    Text(a.final).font(.system(size: 36, weight: .bold, design: .rounded))
                }
                plusSign(shown: phase >= 3)
                PrimerAnatomyBlock(label: "tone · \(a.tone.nickname.lowercased())", tint: toneColor,
                                   shown: phase >= 3, merged: phase >= 4) {
                    OBToneContour(a.tone, lineWidth: 4, showsGrid: false)
                        .frame(width: 40, height: 36)
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Start sound \(a.initial), end sound \(a.final), plus the \(a.tone.name.lowercased()), \(a.tone.nickname)")

            Image(systemName: "arrow.down")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(OBTheme.textTertiary)
                .opacity(phase >= 4 ? 1 : 0)
                .offset(y: phase >= 4 ? 0 : -8)
                .accessibilityHidden(true)

            HStack(alignment: .center, spacing: OBTheme.s4) {
                VStack(alignment: .leading, spacing: 4) {
                    OBToneText(a.syllable, size: 54)
                    HStack(alignment: .firstTextBaseline, spacing: OBTheme.s2) {
                        Text(a.hanzi)
                            .font(OBTheme.hanzi(30))
                            .foregroundStyle(OBTheme.textPrimary)
                        Text(a.english)
                            .font(OBTheme.headline)
                            .foregroundStyle(OBTheme.textSecondary)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(a.syllable), \(a.hanzi), \(a.english)")
                Spacer(minLength: 0)
                OBSpeakButton(size: 56) { OBSpeaker.shared.speak(a.hanzi, slow: true) }
                    .accessibilityLabel("Play \(a.syllable)")
            }
            .padding(OBTheme.s4)
            .background(toneColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(toneColor.opacity(0.3), lineWidth: 1))
            .scaleEffect(phase >= 4 ? 1 : 0.85)
            .opacity(phase >= 4 ? 1 : 0)
        }
        .padding(OBTheme.s4)
        .frame(maxWidth: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(OBTheme.surface)
                .overlay(
                    RadialGradient(colors: [toneColor.opacity(0.18), .clear], center: .bottom, startRadius: 4, endRadius: 260)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                )
        }
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(OBTheme.stroke, lineWidth: 1))
        .overlay(alignment: .topTrailing) {
            Button {
                OBHaptics.tap()
                replays += 1
                assemble(speak: true)
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(OBTheme.textSecondary)
                    .frame(width: 30, height: 30)
                    .background(OBTheme.surfaceHigh, in: Circle())
                    .symbolEffect(.bounce, value: replays)
            }
            .buttonStyle(OBPressableStyle())
            .padding(OBTheme.s2)
            .accessibilityLabel("Replay the animation")
        }
    }

    private func plusSign(shown: Bool) -> some View {
        Text("+")
            .font(.system(size: 22, weight: .bold, design: .rounded))
            .foregroundStyle(OBTheme.textTertiary)
            .padding(.top, 22)
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown ? 1 : 0.4)
            .accessibilityHidden(true)
    }

    private func assemble(speak: Bool) {
        assembleTask?.cancel()
        let hanzi = PinyinPrimer.anatomy.hanzi
        if reduceMotion {
            withAnimation(.easeOut(duration: 0.2)) { phase = 4 }
            if speak { OBSpeaker.shared.speak(hanzi, slow: true) }
            return
        }
        var reset = Transaction()
        reset.disablesAnimations = true
        withTransaction(reset) { phase = 0 }
        assembleTask = Task { @MainActor in
            for p in 1...4 {
                let wait = p == 1 ? 260 : (p == 4 ? 460 : 300)
                try? await Task.sleep(for: .milliseconds(wait))
                if Task.isCancelled { return }
                withAnimation(.spring(duration: 0.5, bounce: 0.38)) { phase = p }
                if p == 4 {
                    OBHaptics.success()
                    if speak { OBSpeaker.shared.speak(hanzi, slow: true) }
                } else {
                    OBHaptics.soft()
                }
            }
        }
    }

    // MARK: Tricky letters

    private var trickySection: some View {
        VStack(alignment: .leading, spacing: OBTheme.s3) {
            HStack(alignment: .firstTextBaseline) {
                Text("Letters that trick English speakers")
                    .font(OBTheme.headline)
                    .foregroundStyle(OBTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: OBTheme.s2)
                Label("Tap", systemImage: "hand.tap.fill")
                    .font(OBTheme.caption)
                    .foregroundStyle(OBTheme.textTertiary)
                    .accessibilityHidden(true)
            }
            ScrollView(.horizontal) {
                HStack(spacing: OBTheme.s3) {
                    ForEach(PinyinPrimer.trickySounds) { sound in
                        PrimerSoundCard(sound: sound)
                            .frame(maxHeight: .infinity)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
            .contentMargins(.horizontal, OBTheme.s5, for: .scrollContent)
            .padding(.horizontal, -OBTheme.s5)
        }
    }
}

/// One part of the syllable (start / end / tone) in the anatomy stage.
private struct PrimerAnatomyBlock<Content: View>: View {
    let label: String
    let tint: Color
    let shown: Bool
    let merged: Bool
    let content: Content

    init(label: String, tint: Color, shown: Bool, merged: Bool, @ViewBuilder content: () -> Content) {
        self.label = label; self.tint = tint; self.shown = shown; self.merged = merged
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 6) {
            content
                .foregroundStyle(tint)
                .frame(minWidth: 52, minHeight: 60)
                .padding(.horizontal, 8)
                .background(tint.opacity(merged ? 0.06 : 0.13), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(tint.opacity(merged ? 0.15 : 0.4), lineWidth: 1))
            Text(label.uppercased())
                .font(.system(.caption2, design: .rounded, weight: .semibold))
                .tracking(0.8)
                .foregroundStyle(OBTheme.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .opacity(shown ? 1 : 0)
        .offset(y: shown ? 0 : -26)
        .scaleEffect(shown ? 1 : 0.6)
    }
}

/// Horizontally scrolling card for a tricky pinyin letter. Tap plays the example and pulses it.
@MainActor
private struct PrimerSoundCard: View {
    let sound: PrimerSound
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var width: CGFloat = 188
    @State private var pulse = false
    @State private var taps = 0

    var body: some View {
        Button(action: play) {
            VStack(alignment: .leading, spacing: OBTheme.s3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(sound.letters)
                        .font(.system(size: 46, weight: .heavy, design: .rounded))
                        .foregroundStyle(OBTheme.gradientGold)
                    Spacer(minLength: 0)
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(pulse ? OBTheme.gold : OBTheme.textTertiary)
                        .symbolEffect(.bounce, value: taps)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("SOUNDS LIKE")
                        .font(.system(.caption2, design: .rounded, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(OBTheme.textTertiary)
                    Text(sound.soundsLike)
                        .font(OBTheme.body.weight(.medium))
                        .foregroundStyle(OBTheme.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Rectangle().fill(OBTheme.stroke).frame(height: 1)
                HStack(alignment: .center, spacing: OBTheme.s3) {
                    Text(sound.exampleHanzi)
                        .font(OBTheme.hanzi(30))
                        .foregroundStyle(OBTheme.textPrimary)
                        .scaleEffect(pulse ? 1.18 : 1)
                        .shadow(color: OBTheme.gold.opacity(pulse ? 0.8 : 0), radius: 12)
                    VStack(alignment: .leading, spacing: 2) {
                        OBToneText(sound.example, size: 16)
                        Text(sound.exampleEnglish)
                            .font(OBTheme.caption)
                            .foregroundStyle(OBTheme.textTertiary)
                    }
                }
            }
            .padding(OBTheme.s4)
            .frame(width: width, alignment: .topLeading)
            .frame(maxHeight: .infinity, alignment: .topLeading)
            .background(OBTheme.surface, in: RoundedRectangle(cornerRadius: OBTheme.radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: OBTheme.radius, style: .continuous)
                .stroke(pulse ? OBTheme.gold.opacity(0.7) : OBTheme.stroke, lineWidth: pulse ? 1.5 : 1))
        }
        .buttonStyle(OBPressableStyle())
        .accessibilityLabel("\(sound.letters), sounds like \(sound.soundsLike). Example: \(sound.example), \(sound.exampleEnglish)")
        .accessibilityHint("Plays the example word")
    }

    private func play() {
        OBHaptics.tap()
        OBSpeaker.shared.speak(sound.exampleHanzi, slow: true)
        taps += 1
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.25, bounce: 0.6)) { pulse = true }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(320))
            withAnimation(.spring(duration: 0.5, bounce: 0.2)) { pulse = false }
        }
    }
}

// MARK: - 2. Tones

/// Tone explorer for mā / má / mǎ / mà / ma. Continue unlocks once all four full tones were heard.
@MainActor
struct TonesStep: View {
    @Bindable var model: OnboardingModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selected: Tone = .first
    @State private var stroke: CGFloat = 0
    @State private var plays = 0

    private var heardCount: Int { Tone.full.filter { model.flow.tonesHeard.contains($0) }.count }

    var body: some View {
        OBStepScaffold(eyebrow: "Lesson 2 · Tones", title: "Same sound, 5 meanings",
                       subtitle: "In Mandarin, pitch changes the word. Tap each tone to hear it.") {
            stage
                .primerAppear(0)
            pills
                .primerAppear(1)
        } actions: {
            if !model.flow.canAdvance {
                hint
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
            Button("Continue") {
                OBSpeaker.shared.stop()
                model.next()
            }
            .buttonStyle(OBPrimaryButtonStyle())
            .disabled(!model.flow.canAdvance)
        }
        .onAppear { drawStroke() }
    }

    // MARK: Stage

    private var stage: some View {
        let tone = selected
        let color = OBTheme.tone(tone)
        let ex = tone.maExample
        return VStack(alignment: .leading, spacing: OBTheme.s4) {
            HStack(alignment: .center, spacing: OBTheme.s2) {
                Text(tone.name.uppercased())
                    .font(OBTheme.caption).tracking(1.1)
                    .foregroundStyle(color)
                Text(tone.nickname)
                    .font(OBTheme.caption)
                    .foregroundStyle(OBTheme.textPrimary)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(color.opacity(0.22), in: Capsule())
                Spacer(minLength: 0)
                OBSpeakButton(size: 44) { play(tone) }
                    .accessibilityLabel("Play \(ex.pinyin) again")
            }

            OBToneContour(tone, progress: stroke, lineWidth: 8)
                .frame(height: 120)

            HStack(alignment: .center, spacing: OBTheme.s4) {
                Text(ex.hanzi)
                    .font(OBTheme.hanzi(76))
                    .foregroundStyle(OBTheme.textPrimary)
                    .shadow(color: color.opacity(0.35), radius: 18)
                VStack(alignment: .leading, spacing: 4) {
                    OBToneText(ex.pinyin, size: 34)
                    Text(ex.english)
                        .font(OBTheme.headline)
                        .foregroundStyle(OBTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .id(tone)
            .transition(reduceMotion ? .opacity : .asymmetric(
                insertion: .scale(scale: 0.92).combined(with: .opacity),
                removal: .opacity))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(tone.name), \(ex.pinyin), \(ex.english)")

            Text(tone.howTo)
                .font(OBTheme.body)
                .foregroundStyle(OBTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            humAlong(tone, color: color)
        }
        .padding(OBTheme.s5)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(OBTheme.surface)
                .overlay(
                    RadialGradient(colors: [color.opacity(0.24), .clear], center: .topTrailing, startRadius: 4, endRadius: 320)
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                )
        }
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(color.opacity(0.35), lineWidth: 1))
        .shadow(color: color.opacity(0.18), radius: 24, y: 10)
    }

    private func humAlong(_ tone: Tone, color: Color) -> some View {
        let numbers = tone.chaoContour.map(String.init).joined(separator: " → ")
        let text = tone == .neutral ? "\(numbers), short and light" : numbers
        return HStack(spacing: OBTheme.s2) {
            Image(systemName: "music.note")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(color)
            Text("Hum along")
                .font(OBTheme.caption)
                .foregroundStyle(OBTheme.textTertiary)
            Text(text)
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(OBTheme.textPrimary)
            Spacer(minLength: 0)
            Text("1 low · 5 high")
                .font(.system(.caption2, design: .rounded))
                .foregroundStyle(OBTheme.textTertiary)
        }
        .padding(.horizontal, OBTheme.s3).padding(.vertical, OBTheme.s2)
        .background(OBTheme.surfaceHigh, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Hum along: pitch \(tone.chaoContour.map(String.init).joined(separator: " to ")), where 1 is low and 5 is high")
    }

    // MARK: Pills

    private var pills: some View {
        HStack(spacing: OBTheme.s2) {
            ForEach(Tone.allCases) { tone in
                PrimerTonePill(tone: tone, selected: tone == selected,
                               heard: model.flow.tonesHeard.contains(tone)) { play(tone) }
            }
        }
    }

    private var hint: some View {
        HStack(spacing: OBTheme.s2) {
            Image(systemName: "hand.tap.fill")
                .foregroundStyle(OBTheme.textTertiary)
            Text("Tap all four tones to continue")
                .font(OBTheme.caption)
                .foregroundStyle(OBTheme.textSecondary)
            Spacer(minLength: OBTheme.s2)
            HStack(spacing: 4) {
                ForEach(Tone.full) { t in
                    Circle()
                        .fill(model.flow.tonesHeard.contains(t) ? OBTheme.tone(t) : OBTheme.surfaceHigh)
                        .frame(width: 7, height: 7)
                }
            }
            Text("\(heardCount)/4")
                .font(.system(.caption, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(OBTheme.textPrimary)
                .contentTransition(.numericText())
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(OBTheme.surfaceHigh, in: Capsule())
        }
        .font(OBTheme.caption)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tap all four tones to continue. \(heardCount) of 4 heard.")
    }

    // MARK: Actions

    private func play(_ tone: Tone) {
        let wasComplete = model.flow.canAdvance
        withAnimation(OBTheme.spring) {
            selected = tone
            model.flow.markHeard(tone)
        }
        if !wasComplete && model.flow.canAdvance {
            OBHaptics.success()
        } else {
            OBHaptics.select()
        }
        OBSpeaker.shared.speak(tone.maExample.hanzi, slow: true)
        drawStroke()
    }

    /// Redraws the contour from 0 to 1 over 0.6s, in step with the speech.
    private func drawStroke() {
        guard !reduceMotion else { stroke = 1; return }
        var reset = Transaction()
        reset.disablesAnimations = true
        withTransaction(reset) { stroke = 0 }
        plays += 1
        let token = plays
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(60))
            guard token == plays else { return }
            withAnimation(.easeInOut(duration: 0.6)) { stroke = 1 }
        }
    }
}

/// Tone-coloured selector pill with a "heard" badge.
private struct PrimerTonePill: View {
    let tone: Tone
    let selected: Bool
    let heard: Bool
    let action: () -> Void

    var body: some View {
        let color = OBTheme.tone(tone)
        Button(action: action) {
            VStack(spacing: 4) {
                Text(tone.symbol)
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .frame(height: 26)
                Text(tone.maExample.pinyin)
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(selected ? Color.white : color)
            .frame(maxWidth: .infinity)
            .padding(.vertical, OBTheme.s3)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(selected ? color.opacity(0.85) : color.opacity(0.12))
            }
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(color.opacity(selected ? 0 : 0.35), lineWidth: 1))
            .shadow(color: color.opacity(selected ? 0.5 : 0), radius: 12, y: 4)
            .overlay(alignment: .topTrailing) {
                if heard {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 16, weight: .bold))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(Color.white, OBTheme.success)
                        .background(Circle().fill(OBTheme.bg).padding(1))
                        .offset(x: 5, y: -5)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                }
            }
        }
        .buttonStyle(OBPressableStyle())
        .accessibilityLabel("\(tone.name), \(tone.maExample.pinyin), \(tone.maExample.english)")
        .accessibilityValue(heard ? "Heard" : "Not heard yet")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: - 3. Tone drill

/// Mixed ear-training drill: single tones, minimal pairs, tone patterns.
@MainActor
struct ToneDrillStep: View {
    @Bindable var model: OnboardingModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0
    @State private var selected: Int?
    @State private var results: [Bool] = []
    @State private var shake: CGFloat = 0
    @State private var pop = false
    @State private var finished = false

    private var questions: [DrillQuestion] { model.drill }
    private var question: DrillQuestion? { questions.indices.contains(index) ? questions[index] : nil }
    private var isLast: Bool { index + 1 >= questions.count }

    private var title: String {
        if finished { return "Your ear, rated" }
        return question?.prompt ?? "Ear training"
    }

    private var subtitle: String? {
        guard !finished, let q = question else { return nil }
        return "\(index + 1) of \(questions.count) · \(kindLabel(q.kind))"
    }

    var body: some View {
        OBStepScaffold(eyebrow: "Ear training", title: title, subtitle: subtitle) {
            PrimerProgressDots(count: questions.count, index: finished ? questions.count : index, results: results)
                .primerAppear(0)
            ZStack(alignment: .top) {
                if finished {
                    PrimerResultsCard(title: "Drill complete", score: PrimerScore.from(results),
                                      message: PrimerScore.from(results).verdict, tint: OBTheme.success)
                        .transition(primerQuestionTransition(reduceMotion: reduceMotion))
                } else if let q = question {
                    questionBody(q)
                        .id(q.id)
                        .transition(primerQuestionTransition(reduceMotion: reduceMotion))
                }
            }
            .primerAppear(1)
        } actions: {
            actions
        }
        .task {
            if questions.isEmpty { model.next() }
        }
        .task(id: index) {
            guard !finished, let q = question else { return }
            try? await Task.sleep(for: .milliseconds(450))
            if Task.isCancelled || selected != nil { return }
            speak(q)
        }
        .onDisappear { OBSpeaker.shared.stop() }
    }

    @ViewBuilder private var actions: some View {
        if finished {
            Button("Continue") { model.next() }
                .buttonStyle(OBPrimaryButtonStyle())
        } else if selected != nil {
            Button(isLast ? "See results" : "Next", action: advance)
                .buttonStyle(OBPrimaryButtonStyle())
                .transition(.opacity.combined(with: .move(edge: .bottom)))
        } else {
            Text("Listen, then pick an answer")
                .font(OBTheme.caption)
                .foregroundStyle(OBTheme.textTertiary)
                .frame(maxWidth: .infinity, minHeight: 54)
        }
    }

    // MARK: Question

    private func questionBody(_ q: DrillQuestion) -> some View {
        VStack(spacing: OBTheme.s5) {
            listenCard(q)
            choices(q)
            if let selected {
                PrimerRevealPanel(correct: q.isCorrect(selected), hanzi: q.spoken, pinyin: q.pinyin,
                                  english: q.english, note: revealNote(q)) { speak(q) }
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
    }

    private func listenCard(_ q: DrillQuestion) -> some View {
        VStack(spacing: OBTheme.s3) {
            ZStack {
                Circle()
                    .fill(OBTheme.tone(.third).opacity(0.08))
                    .frame(width: 150, height: 150)
                Circle()
                    .stroke(OBTheme.tone(.third).opacity(0.18), lineWidth: 1)
                    .frame(width: 124, height: 124)
                OBSpeakButton(size: 92) { speak(q) }
                    .accessibilityLabel("Play the sound again")
            }
            HStack(spacing: 6) {
                Image(systemName: q.kind == .singleTone ? "tortoise.fill" : "ear.fill")
                Text(q.kind == .singleTone ? "Played slowly · tap to replay" : "Tap to replay")
            }
            .font(OBTheme.caption)
            .foregroundStyle(OBTheme.textTertiary)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func choices(_ q: DrillQuestion) -> some View {
        let indexed = Array(q.choices.enumerated())
        switch q.kind {
        case .singleTone, .tonePair:
            LazyVGrid(columns: [GridItem(.flexible(), spacing: OBTheme.s3), GridItem(.flexible(), spacing: OBTheme.s3)],
                      spacing: OBTheme.s3) {
                ForEach(indexed, id: \.offset) { i, choice in
                    PrimerAnswerCard(state: state(for: i, in: q), shake: shakeValue(for: i, in: q),
                                     popped: pop && i == q.answerIndex, alignment: .center,
                                     action: { tap(i, in: q) }) {
                        gridLabel(q.kind, choice)
                    }
                    .accessibilityLabel(accessibilityLabel(for: choice, kind: q.kind))
                }
            }
        case .minimalPair:
            VStack(spacing: OBTheme.s3) {
                ForEach(indexed, id: \.offset) { i, choice in
                    PrimerAnswerCard(state: state(for: i, in: q), shake: shakeValue(for: i, in: q),
                                     popped: pop && i == q.answerIndex, alignment: .leading,
                                     action: { tap(i, in: q) }) {
                        pairLabel(choice, answered: selected != nil)
                    }
                    .accessibilityLabel(accessibilityLabel(for: choice, kind: q.kind))
                    .accessibilityHint(selected != nil ? "Plays this word" : "")
                }
            }
        }
    }

    private func gridLabel(_ kind: DrillKind, _ choice: DrillChoice) -> some View {
        VStack(spacing: OBTheme.s2) {
            OBToneContour(tones: choice.tones, lineWidth: 4, showsGrid: false)
                .frame(height: 30)
            if kind == .singleTone {
                OBToneText(choice.label, size: 26)
            } else {
                HStack(spacing: 6) {
                    ForEach(Array(choice.tones.enumerated()), id: \.offset) { j, t in
                        if j > 0 {
                            Text("+").foregroundStyle(OBTheme.textTertiary)
                        }
                        Text(t == .neutral ? "·" : "\(t.number)").foregroundStyle(OBTheme.tone(t))
                    }
                }
                .font(.system(size: 24, weight: .bold, design: .rounded))
            }
            Text(choice.detail)
                .font(OBTheme.caption)
                .foregroundStyle(OBTheme.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }

    private func pairLabel(_ choice: DrillChoice, answered: Bool) -> some View {
        HStack(spacing: OBTheme.s4) {
            OBToneContour(tones: choice.tones, lineWidth: 4, showsGrid: false)
                .frame(width: 52, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                OBToneText(choice.label, size: 26)
                Text(choice.detail)
                    .font(OBTheme.body)
                    .foregroundStyle(OBTheme.textSecondary)
            }
            Spacer(minLength: 0)
            if answered && choice.spoken != nil {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(OBTheme.textPrimary)
                    .frame(width: 34, height: 34)
                    .background(OBTheme.surfaceHigh, in: Circle())
                    .transition(.scale.combined(with: .opacity))
            }
        }
    }

    // MARK: Logic

    private func state(for i: Int, in q: DrillQuestion) -> PrimerChoiceState {
        guard let selected else { return .idle }
        if i == q.answerIndex { return .correct }
        if i == selected { return .wrong }
        return .dimmed
    }

    private func shakeValue(for i: Int, in q: DrillQuestion) -> CGFloat {
        (selected == i && !q.isCorrect(i)) ? shake : 0
    }

    private func tap(_ i: Int, in q: DrillQuestion) {
        if selected != nil {
            // After answering, minimal-pair cards replay their own word.
            if q.kind == .minimalPair, let s = q.choices[i].spoken {
                OBHaptics.soft()
                OBSpeaker.shared.speak(s, slow: true)
            }
            return
        }
        let ok = q.isCorrect(i)
        withAnimation(OBTheme.spring) {
            selected = i
            results.append(ok)
        }
        model.flow.toneScore.record(correct: ok)
        PrimerFeedback.react(correct: ok, reduceMotion: reduceMotion, shake: $shake, pop: $pop)
    }

    private func advance() {
        OBSpeaker.shared.stop()
        shake = 0
        pop = false
        if !isLast {
            withAnimation(OBTheme.spring) {
                selected = nil
                index += 1
            }
            OBHaptics.tap()
        } else {
            withAnimation(OBTheme.spring) { finished = true }
            OBHaptics.success()
        }
    }

    private func speak(_ q: DrillQuestion) {
        OBSpeaker.shared.speak(q.spoken, slow: q.kind == .singleTone)
    }

    private func kindLabel(_ kind: DrillKind) -> String {
        switch kind {
        case .singleTone: "Single tone"
        case .minimalPair: "Minimal pair"
        case .tonePair: "Tone pattern"
        }
    }

    private func revealNote(_ q: DrillQuestion) -> String? {
        switch q.kind {
        case .singleTone:
            guard let t = q.answer.tones.first else { return nil }
            return "\(t.name): \(t.nickname.lowercased())."
        case .minimalPair:
            return "Tap either card to compare the two."
        case .tonePair:
            return "Said as \(q.answer.label): \(q.answer.detail.lowercased())."
        }
    }

    private func accessibilityLabel(for choice: DrillChoice, kind: DrillKind) -> String {
        switch kind {
        case .singleTone:
            let name = choice.tones.first?.name ?? ""
            return "\(name), \(choice.label), \(choice.detail)"
        case .minimalPair:
            return "\(choice.label), \(choice.detail)"
        case .tonePair:
            let names = choice.tones.map(\.name).joined(separator: " then ")
            return "Tone pattern \(choice.label): \(names)"
        }
    }
}

// MARK: - 4. Starter deck

/// Ten paged word cards with audio; untick words you already know.
@MainActor
struct StarterDeckStep: View {
    @Bindable var model: OnboardingModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var current: String?

    private let words = StarterDeck.words

    private var keptCount: Int { model.flow.keptWords.count }

    private var addTitle: String {
        switch keptCount {
        case 0: "Keep at least 1 word"
        case 1: "Add 1 word"
        default: "Add \(keptCount) words"
        }
    }

    var body: some View {
        OBStepScaffold(eyebrow: "Your first 10 words", title: "Greetings & numbers",
                       subtitle: "Swipe through. Tap to hear. Untick any you already know.") {
            pager
                .primerAppear(0)
            overview
                .primerAppear(1)
        } actions: {
            Button(addTitle) {
                OBSpeaker.shared.stop()
                OBHaptics.success()
                model.next()
            }
            .buttonStyle(OBPrimaryButtonStyle())
            .disabled(!model.flow.canAdvance)
        }
        .onAppear {
            if current == nil { current = words.first?.hanzi }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(650))
            if !Task.isCancelled, let c = current { speak(c) }
        }
        .onChange(of: current) { old, new in
            guard old != nil, let new else { return }
            OBHaptics.select()
            speak(new)
        }
        .onDisappear { OBSpeaker.shared.stop() }
    }

    private var pager: some View {
        ScrollView(.horizontal) {
            HStack(spacing: OBTheme.s3) {
                ForEach(words) { word in
                    PrimerWordCard(word: word,
                                   kept: !model.flow.excludedWords.contains(word.hanzi),
                                   isCurrent: word.hanzi == (current ?? words.first?.hanzi),
                                   onToggle: { toggle(word) },
                                   onSpeak: { speak(word.hanzi) })
                        .containerRelativeFrame(.horizontal) { length, _ in max(0, length - OBTheme.s5 * 2 - OBTheme.s3) }
                        .frame(maxHeight: .infinity)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $current)
        .scrollIndicators(.hidden)
        .contentMargins(.horizontal, OBTheme.s5, for: .scrollContent)
        .padding(.horizontal, -OBTheme.s5)
    }

    private var overview: some View {
        VStack(alignment: .leading, spacing: OBTheme.s3) {
            HStack(alignment: .firstTextBaseline) {
                Text("Your deck")
                    .font(OBTheme.headline)
                    .foregroundStyle(OBTheme.textPrimary)
                Spacer()
                Text("\(keptCount) of \(words.count) kept")
                    .font(OBTheme.caption)
                    .monospacedDigit()
                    .foregroundStyle(OBTheme.textSecondary)
                    .contentTransition(.numericText())
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: OBTheme.s2), count: 5),
                      spacing: OBTheme.s2) {
                ForEach(words) { word in
                    PrimerDeckCell(word: word,
                                   kept: !model.flow.excludedWords.contains(word.hanzi),
                                   isCurrent: word.hanzi == current) { jump(to: word) }
                }
            }
        }
    }

    private func toggle(_ word: StarterWord) {
        OBHaptics.select()
        withAnimation(OBTheme.spring) { model.flow.toggleWord(word.hanzi) }
    }

    private func jump(to word: StarterWord) {
        guard word.hanzi != current else {
            OBHaptics.tap()
            speak(word.hanzi)
            return
        }
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : OBTheme.spring) { current = word.hanzi }
    }

    private func speak(_ hanzi: String) {
        OBSpeaker.shared.speak(hanzi, slow: hanzi.count == 1)
    }
}

/// One starter word, full detail.
private struct PrimerWordCard: View {
    let word: StarterWord
    let kept: Bool
    let isCurrent: Bool
    let onToggle: () -> Void
    let onSpeak: () -> Void

    private var tint: Color { OBTheme.tone(word.tones.first ?? .neutral) }

    var body: some View {
        VStack(alignment: .leading, spacing: OBTheme.s4) {
            HStack(alignment: .center) {
                Text(word.category.title.uppercased())
                    .font(.system(.caption2, design: .rounded, weight: .bold))
                    .tracking(1)
                    .foregroundStyle(OBTheme.textSecondary)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(OBTheme.surfaceHigh, in: Capsule())
                Spacer(minLength: OBTheme.s2)
                keepToggle
            }

            HStack(alignment: .center, spacing: OBTheme.s3) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(word.hanzi)
                        .font(OBTheme.hanzi(72))
                        .foregroundStyle(OBTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .shadow(color: tint.opacity(0.3), radius: 16)
                    OBToneText(word.pinyin, size: 26)
                    Text(word.english)
                        .font(OBTheme.title)
                        .foregroundStyle(OBTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(word.hanzi), \(word.pinyin), \(word.english)")
                Spacer(minLength: 0)
                OBSpeakButton(size: 56, action: onSpeak)
                    .accessibilityLabel("Play \(word.english)")
            }

            toneRow

            Text(word.hook)
                .font(OBTheme.body)
                .foregroundStyle(OBTheme.textPrimary.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)

            if let note = word.spokenNote {
                HStack(alignment: .top, spacing: OBTheme.s2) {
                    Image(systemName: "waveform")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(OBTheme.gold)
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("How it's actually said")
                            .font(OBTheme.caption)
                            .foregroundStyle(OBTheme.gold)
                        Text(note)
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(OBTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(OBTheme.s3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(OBTheme.gold.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(OBTheme.gold.opacity(0.2), lineWidth: 1))
                .accessibilityElement(children: .combine)
            }

            Spacer(minLength: 0)
        }
        .padding(OBTheme.s5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(OBTheme.surface)
                .overlay(
                    LinearGradient(colors: [tint.opacity(0.16), .clear], startPoint: .topTrailing, endPoint: .center)
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                )
        }
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous)
            .stroke(isCurrent ? tint.opacity(0.4) : OBTheme.stroke, lineWidth: 1))
        .saturation(kept ? 1 : 0.15)
        .opacity(kept ? 1 : 0.72)
        .scaleEffect(isCurrent ? 1 : 0.96)
        .animation(OBTheme.spring, value: isCurrent)
        .animation(OBTheme.spring, value: kept)
        .accessibilityElement(children: .contain)
    }

    private var toneRow: some View {
        HStack(spacing: OBTheme.s2) {
            ForEach(Array(word.tones.enumerated()), id: \.offset) { _, tone in
                VStack(spacing: 4) {
                    OBToneContour(tone, lineWidth: 3, showsGrid: false)
                        .frame(width: 40, height: 22)
                    Text(tone.nickname)
                        .font(.system(.caption2, design: .rounded, weight: .semibold))
                        .foregroundStyle(OBTheme.tone(tone))
                        .lineLimit(1)
                }
                .padding(.horizontal, 8).padding(.vertical, 6)
                .background(OBTheme.tone(tone).opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tones: " + word.tones.map(\.name).joined(separator: ", "))
    }

    private var keepToggle: some View {
        Button(action: onToggle) {
            HStack(spacing: 6) {
                Image(systemName: kept ? "checkmark.circle.fill" : "circle")
                    .contentTransition(.symbolEffect(.replace))
                Text(kept ? "Keep" : "Know it")
            }
            .font(.system(.subheadline, design: .rounded, weight: .semibold))
            .foregroundStyle(kept ? OBTheme.success : OBTheme.textSecondary)
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(kept ? OBTheme.success.opacity(0.15) : OBTheme.surfaceHigh, in: Capsule())
            .overlay(Capsule().stroke(kept ? OBTheme.success.opacity(0.35) : OBTheme.stroke, lineWidth: 1))
        }
        .buttonStyle(OBPressableStyle())
        .accessibilityLabel("Keep \(word.english) in my deck")
        .accessibilityValue(kept ? "Kept" : "Removed, already known")
    }
}

/// Small tile in the deck overview grid.
private struct PrimerDeckCell: View {
    let word: StarterWord
    let kept: Bool
    let isCurrent: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text(word.hanzi)
                    .font(OBTheme.hanzi(22))
                    .foregroundStyle(OBTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Image(systemName: kept ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(kept ? OBTheme.success : OBTheme.textTertiary)
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .padding(.horizontal, 4)
            .background(isCurrent ? OBTheme.accentSoft : OBTheme.surface,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(isCurrent ? OBTheme.accent.opacity(0.8) : OBTheme.stroke, lineWidth: isCurrent ? 1.5 : 1))
            .opacity(kept ? 1 : 0.5)
        }
        .buttonStyle(OBPressableStyle())
        .accessibilityLabel("\(word.hanzi), \(word.english)")
        .accessibilityValue(kept ? "Kept" : "Removed")
        .accessibilityHint("Shows this card")
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

// MARK: - 5. Word quiz

/// "What does it mean?" over the words the learner kept.
@MainActor
struct WordQuizStep: View {
    @Bindable var model: OnboardingModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0
    @State private var selected: String?
    @State private var results: [Bool] = []
    @State private var shake: CGFloat = 0
    @State private var pop = false
    @State private var finished = false

    private var questions: [WordQuestion] {
        let kept = Set(model.flow.keptWords.map(\.hanzi))
        return model.wordQuestions.filter { kept.contains($0.word.hanzi) }
    }
    private var question: WordQuestion? { questions.indices.contains(index) ? questions[index] : nil }
    private var isLast: Bool { index + 1 >= questions.count }

    var body: some View {
        OBStepScaffold(eyebrow: "Quick check", title: "What does it mean?") {
            if !questions.isEmpty {
                PrimerProgressDots(count: questions.count, index: finished ? questions.count : index, results: results)
                    .primerAppear(0)
            }
            ZStack(alignment: .top) {
                if finished {
                    let score = PrimerScore.from(results)
                    PrimerResultsCard(title: "Nice!", score: score, message: resultMessage(score), tint: OBTheme.gold)
                        .transition(primerQuestionTransition(reduceMotion: reduceMotion))
                } else if let q = question {
                    questionBody(q)
                        .id(q.id)
                        .transition(primerQuestionTransition(reduceMotion: reduceMotion))
                }
            }
            .primerAppear(1)
        } actions: {
            actions
        }
        .task {
            if questions.isEmpty { model.next() }
        }
        .task(id: index) {
            guard !finished, let q = question else { return }
            try? await Task.sleep(for: .milliseconds(450))
            if Task.isCancelled || selected != nil { return }
            speak(q)
        }
        .onDisappear { OBSpeaker.shared.stop() }
    }

    @ViewBuilder private var actions: some View {
        if finished {
            Button("Continue") { model.next() }
                .buttonStyle(OBPrimaryButtonStyle())
        } else if selected != nil {
            Button(isLast ? "See results" : "Next", action: advance)
                .buttonStyle(OBPrimaryButtonStyle())
                .transition(.opacity.combined(with: .move(edge: .bottom)))
        } else {
            Text("Pick the meaning")
                .font(OBTheme.caption)
                .foregroundStyle(OBTheme.textTertiary)
                .frame(maxWidth: .infinity, minHeight: 54)
        }
    }

    private func questionBody(_ q: WordQuestion) -> some View {
        VStack(spacing: OBTheme.s5) {
            promptCard(q)
            VStack(spacing: OBTheme.s3) {
                ForEach(q.choices, id: \.self) { choice in
                    PrimerAnswerCard(state: state(for: choice, in: q), shake: shakeValue(for: choice, in: q),
                                     popped: pop && q.isCorrect(choice), alignment: .leading,
                                     action: { tap(choice, in: q) }) {
                        HStack {
                            Text(choice)
                                .font(OBTheme.headline)
                                .foregroundStyle(OBTheme.textPrimary)
                            Spacer(minLength: 0)
                        }
                    }
                    .accessibilityLabel(choice)
                }
            }
            if let selected {
                PrimerRevealPanel(correct: q.isCorrect(selected), hanzi: q.word.hanzi, pinyin: q.word.pinyin,
                                  english: q.word.english, note: q.word.hook) { speak(q) }
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
    }

    private func promptCard(_ q: WordQuestion) -> some View {
        let tint = OBTheme.tone(q.word.tones.first ?? .neutral)
        return VStack(spacing: OBTheme.s3) {
            Text(q.word.hanzi)
                .font(OBTheme.hanzi(88))
                .foregroundStyle(OBTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .shadow(color: tint.opacity(0.35), radius: 18)
            OBToneText(q.word.pinyin, size: 26)
            OBSpeakButton(size: 52) { speak(q) }
                .accessibilityLabel("Play \(q.word.pinyin)")
                .padding(.top, OBTheme.s1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, OBTheme.s5)
        .padding(.horizontal, OBTheme.s4)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(OBTheme.surface)
                .overlay(
                    RadialGradient(colors: [tint.opacity(0.2), .clear], center: .top, startRadius: 4, endRadius: 240)
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                )
        }
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(OBTheme.stroke, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(q.word.hanzi), \(q.word.pinyin)")
    }

    private func state(for choice: String, in q: WordQuestion) -> PrimerChoiceState {
        guard let selected else { return .idle }
        if q.isCorrect(choice) { return .correct }
        if choice == selected { return .wrong }
        return .dimmed
    }

    private func shakeValue(for choice: String, in q: WordQuestion) -> CGFloat {
        (selected == choice && !q.isCorrect(choice)) ? shake : 0
    }

    private func tap(_ choice: String, in q: WordQuestion) {
        guard selected == nil else { return }
        let ok = q.isCorrect(choice)
        withAnimation(OBTheme.spring) {
            selected = choice
            results.append(ok)
        }
        model.flow.wordScore.record(correct: ok)
        PrimerFeedback.react(correct: ok, reduceMotion: reduceMotion, shake: $shake, pop: $pop)
    }

    private func advance() {
        OBSpeaker.shared.stop()
        shake = 0
        pop = false
        if !isLast {
            withAnimation(OBTheme.spring) {
                selected = nil
                index += 1
            }
            OBHaptics.tap()
        } else {
            withAnimation(OBTheme.spring) { finished = true }
            OBHaptics.success()
        }
    }

    private func speak(_ q: WordQuestion) {
        OBSpeaker.shared.speak(q.word.hanzi, slow: q.word.hanzi.count == 1)
    }

    private func resultMessage(_ score: QuizScore) -> String {
        let total = score.answered
        if score.correct == total {
            return "All \(total) right. These words are in your deck, and you'll spot them in your first reels."
        }
        return "\(score.correct) of \(total) right. Your deck will bring back the tricky ones until they stick."
    }
}

// MARK: - Shared quiz helpers (private to this file)

private enum PrimerChoiceState: Equatable {
    case idle, correct, wrong, dimmed
}

/// Horizontal shake for a wrong answer. Animate `animatableData` by +1 to shake once.
private struct PrimerShake: GeometryEffect {
    var travel: CGFloat = 9
    var shakesPerUnit: CGFloat = 3
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: travel * sin(animatableData * .pi * 2 * shakesPerUnit), y: 0))
    }
}

/// Haptics plus pop / shake for an answer.
@MainActor
private enum PrimerFeedback {
    static func react(correct: Bool, reduceMotion: Bool, shake: Binding<CGFloat>, pop: Binding<Bool>) {
        if correct {
            OBHaptics.success()
            guard !reduceMotion else { return }
            withAnimation(.spring(duration: 0.22, bounce: 0.6)) { pop.wrappedValue = true }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(230))
                withAnimation(.spring(duration: 0.45, bounce: 0.3)) { pop.wrappedValue = false }
            }
        } else {
            OBHaptics.error()
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 0.42)) { shake.wrappedValue += 1 }
        }
    }
}

private enum PrimerScore {
    /// Rebuilds a score from this session's answers (so revisiting a step doesn't double-count the display).
    static func from(_ results: [Bool]) -> QuizScore {
        var s = QuizScore()
        for r in results { s.record(correct: r) }
        return s
    }
}

private func primerQuestionTransition(reduceMotion: Bool) -> AnyTransition {
    reduceMotion ? .opacity : .asymmetric(
        insertion: .move(edge: .trailing).combined(with: .opacity),
        removal: .move(edge: .leading).combined(with: .opacity))
}

/// Answer card with idle / correct / wrong / dimmed looks, glow, pop and shake.
private struct PrimerAnswerCard<Content: View>: View {
    let state: PrimerChoiceState
    let shake: CGFloat
    let popped: Bool
    let alignment: Alignment
    let action: () -> Void
    let content: Content

    init(state: PrimerChoiceState, shake: CGFloat, popped: Bool, alignment: Alignment,
         action: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.state = state; self.shake = shake; self.popped = popped
        self.alignment = alignment; self.action = action
        self.content = content()
    }

    private var fill: Color {
        switch state {
        case .correct: OBTheme.success.opacity(0.16)
        case .wrong: OBTheme.accent.opacity(0.14)
        case .idle, .dimmed: OBTheme.surface
        }
    }

    private var border: Color {
        switch state {
        case .correct: OBTheme.success.opacity(0.9)
        case .wrong: OBTheme.accent.opacity(0.9)
        case .idle, .dimmed: OBTheme.stroke
        }
    }

    var body: some View {
        Button(action: action) {
            content
                .padding(OBTheme.s4)
                .frame(maxWidth: .infinity, minHeight: 64, alignment: alignment)
                .background(fill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(border, lineWidth: state == .idle || state == .dimmed ? 1 : 1.5))
                .overlay(alignment: .topTrailing) { badge }
                .shadow(color: state == .correct ? OBTheme.success.opacity(0.45) : .clear, radius: 16)
        }
        .buttonStyle(OBPressableStyle())
        .scaleEffect(popped ? 1.05 : 1)
        .opacity(state == .dimmed ? 0.45 : 1)
        .modifier(PrimerShake(animatableData: shake))
        .accessibilityValue(accessibilityValue)
    }

    @ViewBuilder private var badge: some View {
        switch state {
        case .correct:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(OBTheme.success)
                .padding(8)
                .transition(.scale.combined(with: .opacity))
        case .wrong:
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(OBTheme.accent)
                .padding(8)
                .transition(.scale.combined(with: .opacity))
        case .idle, .dimmed:
            EmptyView()
        }
    }

    private var accessibilityValue: String {
        switch state {
        case .correct: "Correct answer"
        case .wrong: "Your answer, incorrect"
        case .idle, .dimmed: ""
        }
    }
}

/// What was actually said, shown after answering.
private struct PrimerRevealPanel: View {
    let correct: Bool
    let hanzi: String
    let pinyin: String
    let english: String
    let note: String?
    let replay: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: OBTheme.s4) {
            VStack(alignment: .leading, spacing: 6) {
                Label(correct ? "Correct!" : "Not quite. You heard:",
                      systemImage: correct ? "checkmark.seal.fill" : "ear.fill")
                    .font(OBTheme.headline)
                    .foregroundStyle(correct ? OBTheme.success : OBTheme.gold)
                HStack(alignment: .firstTextBaseline, spacing: OBTheme.s3) {
                    Text(hanzi)
                        .font(OBTheme.hanzi(34))
                        .foregroundStyle(OBTheme.textPrimary)
                    OBToneText(pinyin, size: 20)
                }
                Text(english)
                    .font(OBTheme.body)
                    .foregroundStyle(OBTheme.textSecondary)
                if let note {
                    Text(note)
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(OBTheme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            OBSpeakButton(size: 44, action: replay)
                .accessibilityLabel("Play \(pinyin) again")
        }
        .padding(OBTheme.s4)
        .background(OBTheme.surfaceHigh, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .stroke((correct ? OBTheme.success : OBTheme.gold).opacity(0.3), lineWidth: 1))
    }
}

/// Slim per-question progress row: green / red for answered, a wide pill for the current one.
private struct PrimerProgressDots: View {
    let count: Int
    let index: Int
    let results: [Bool]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<max(count, 0), id: \.self) { i in
                Capsule()
                    .fill(color(for: i))
                    .frame(width: i == index ? 22 : 8, height: 8)
            }
        }
        .animation(OBTheme.spring, value: index)
        .animation(OBTheme.spring, value: results.count)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Question \(min(index + 1, count)) of \(count), \(results.filter { $0 }.count) correct")
    }

    private func color(for i: Int) -> Color {
        if i < results.count { return results[i] ? OBTheme.success : OBTheme.accent }
        if i == index { return OBTheme.textPrimary }
        return OBTheme.surfaceHigh
    }
}

/// End-of-quiz card with an animated score ring.
@MainActor
private struct PrimerResultsCard: View {
    let title: String
    let score: QuizScore
    let message: String
    let tint: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ring: CGFloat = 0

    var body: some View {
        VStack(spacing: OBTheme.s5) {
            ZStack {
                Circle()
                    .stroke(OBTheme.surfaceHigh, lineWidth: 14)
                Circle()
                    .trim(from: 0, to: ring)
                    .stroke(AngularGradient(colors: [tint.opacity(0.55), tint], center: .center),
                            style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: tint.opacity(0.5), radius: 10)
                VStack(spacing: 2) {
                    Text("\(score.correct)/\(score.answered)")
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(OBTheme.textPrimary)
                    Text("correct")
                        .font(OBTheme.caption)
                        .foregroundStyle(OBTheme.textSecondary)
                }
            }
            .frame(width: 160, height: 160)
            .padding(.top, OBTheme.s2)

            VStack(spacing: OBTheme.s2) {
                Text(title)
                    .font(OBTheme.title)
                    .foregroundStyle(OBTheme.textPrimary)
                Text(message)
                    .font(OBTheme.body)
                    .foregroundStyle(OBTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: OBTheme.s3) {
                PrimerStatTile(symbol: "flame.fill", value: "\(score.bestStreak)", label: "Best streak", tint: OBTheme.gold)
                PrimerStatTile(symbol: "scope", value: "\(Int((score.fraction * 100).rounded()))%", label: "Accuracy", tint: tint)
            }
        }
        .padding(OBTheme.s5)
        .frame(maxWidth: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(OBTheme.surface)
                .overlay(
                    RadialGradient(colors: [tint.opacity(0.18), .clear], center: .top, startRadius: 4, endRadius: 260)
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                )
        }
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(OBTheme.stroke, lineWidth: 1))
        .onAppear {
            let target = CGFloat(score.fraction)
            if reduceMotion {
                ring = target
            } else {
                withAnimation(.easeOut(duration: 1.1).delay(0.25)) { ring = target }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct PrimerStatTile: View {
    let symbol: String
    let value: String
    let label: String
    let tint: Color

    var body: some View {
        HStack(spacing: OBTheme.s2) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 0) {
                Text(value)
                    .font(.system(.headline, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(OBTheme.textPrimary)
                Text(label)
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(OBTheme.textTertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(OBTheme.s3)
        .frame(maxWidth: .infinity)
        .background(OBTheme.surfaceHigh, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - Entrance animation

/// Fades and lifts content in, staggered by `index`. Honours Reduce Motion.
private struct PrimerAppear: ViewModifier {
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 18)
            .onAppear {
                guard !shown else { return }
                let animation: Animation = reduceMotion
                    ? .easeOut(duration: 0.2)
                    : OBTheme.spring.delay(0.08 + Double(index) * 0.08)
                withAnimation(animation) { shown = true }
            }
    }
}

private extension View {
    func primerAppear(_ index: Int) -> some View {
        modifier(PrimerAppear(index: index))
    }
}

// MARK: - Previews

#Preview("Pinyin intro") {
    ZStack {
        OBBackground()
        PinyinIntroStep(model: .preview(at: .pinyinIntro))
    }
    .preferredColorScheme(.dark)
}

#Preview("Tones") {
    ZStack {
        OBBackground(glow: OBTheme.tone(.third))
        TonesStep(model: .preview(at: .tones))
    }
    .preferredColorScheme(.dark)
}

#Preview("Tone drill") {
    ZStack {
        OBBackground(glow: OBTheme.tone(.third))
        ToneDrillStep(model: .preview(at: .toneDrill))
    }
    .preferredColorScheme(.dark)
}

#Preview("Starter deck") {
    ZStack {
        OBBackground()
        StarterDeckStep(model: .preview(at: .starterDeck))
    }
    .preferredColorScheme(.dark)
}

#Preview("Word quiz") {
    ZStack {
        OBBackground()
        WordQuizStep(model: .preview(at: .wordQuiz))
    }
    .preferredColorScheme(.dark)
}
