import SwiftUI
import PracticeCore

/// Runs one practice session: questions, feedback, scoring, then results.
public struct PracticeSessionView: View {
    private let mode: PracticeMode
    private let initialQuestions: [Question]
    private let toneRounds: Int
    private let storeOverride: PracticeStore?
    private let speakerOverride: (any PracticeSpeaking)?
    private let onAddToDeck: ((PracticeItem) -> Void)?
    private let onFinish: (PracticeResult) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var session: PracticeSession
    @State private var trainer: ToneTrainer?
    @State private var didStart = false
    @State private var finalResult: PracticeResult?

    // Per-question state
    @State private var selectedChoice: String?
    @State private var verdict: Verdict?
    @State private var earnedXP = 0
    @State private var typedText = ""
    @State private var typingResult: TypingResult?
    @State private var typingShakes: CGFloat = 0
    @State private var addedHanzi: Set<String> = []
    @State private var correctHanzi: [String] = []

    // Audio
    @State private var isPlaying = false
    @State private var playToken = 0

    // Haptics
    @State private var successTick = 0
    @State private var errorTick = 0
    @State private var selectionTick = 0
    @State private var impactTick = 0

    @FocusState private var typingFocused: Bool

    public init(mode: PracticeMode,
                questions: [Question],
                toneRounds: Int = 12,
                store: PracticeStore? = nil,
                speaker: (any PracticeSpeaking)? = nil,
                onAddToDeck: ((PracticeItem) -> Void)? = nil,
                onFinish: @escaping (PracticeResult) -> Void) {
        self.mode = mode
        self.initialQuestions = questions
        self.toneRounds = max(1, toneRounds)
        self.storeOverride = store
        self.speakerOverride = speaker
        self.onAddToDeck = onAddToDeck
        self.onFinish = onFinish
        _session = State(initialValue: PracticeSession(mode: mode, questions: questions))
    }

    // MARK: - Resolved dependencies

    @MainActor private var store: PracticeStore { storeOverride ?? PracticeStore.shared }
    @MainActor private var speaker: any PracticeSpeaking { speakerOverride ?? PracticeSpeaker.shared }

    private var usesTrainer: Bool { mode == .tones && initialQuestions.isEmpty }
    private var gradient: LinearGradient { PracticeTheme.gradient(mode) }

    private var progress: Double {
        let total = usesTrainer ? toneRounds : session.questions.count
        guard total > 0 else { return 1 }
        return Double(session.answers.count) / Double(total)
    }

    // MARK: - Body

    public var body: some View {
        ZStack {
            PracticeBackground(mode: mode)
            if let result = finalResult {
                ResultsView(result: result,
                            onAddToDeck: onAddToDeck,
                            onRetry: { restart() },
                            onDone: { dismiss() })
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            } else {
                sessionContent
                    .transition(.opacity)
            }
        }
        .preferredColorScheme(.dark)
        .sensoryFeedback(.success, trigger: successTick)
        .sensoryFeedback(.error, trigger: errorTick)
        .sensoryFeedback(.selection, trigger: selectionTick)
        .sensoryFeedback(.impact(weight: .light), trigger: impactTick)
        .onAppear {
            if !didStart { start() }
        }
        .onDisappear {
            speaker.stop()
        }
    }

    private var sessionContent: some View {
        VStack(spacing: 0) {
            topBar
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 8)
            ScrollView {
                ZStack {
                    if let q = session.current {
                        questionCard(q)
                            .id(q.id)
                            .transition(.asymmetric(
                                insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .move(edge: .leading).combined(with: .opacity)
                            ))
                    }
                }
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let v = verdict, let q = session.current {
                    feedbackPanel(q, verdict: v)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: 14) {
            Button {
                impactTick += 1
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(PracticeTheme.textSecondary)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(PracticeTheme.surface))
                    .overlay(Circle().strokeBorder(PracticeTheme.surfaceStroke, lineWidth: 1))
                    .contentShape(Circle())
            }
            .buttonStyle(PressableStyle())
            .keyboardShortcut(.cancelAction)
            .accessibilityLabel("Close")

            PracticeProgressBar(progress: progress, gradient: gradient)

            ComboBadge(combo: session.combo)

            HStack(spacing: 4) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(PracticeTheme.almost)
                Text("\(session.xp)")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(PracticeTheme.textPrimary)
                    .contentTransition(.numericText(value: Double(session.xp)))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(PracticeTheme.surface))
            .overlay(Capsule().strokeBorder(PracticeTheme.surfaceStroke, lineWidth: 1))
            .animation(PracticeTheme.spring, value: session.xp)
            .accessibilityLabel("\(session.xp) XP")
        }
    }

    // MARK: - Question cards

    @ViewBuilder
    private func questionCard(_ q: Question) -> some View {
        switch q.kind {
        case .tone: toneCard(q)
        case .listening: listeningCard(q)
        case .meaning: meaningCard(q)
        case .cloze: clozeCard(q)
        case .typing: typingCard(q)
        }
    }

    private func promptLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 12, weight: .bold, design: .rounded))
            .tracking(1.4)
            .foregroundStyle(PracticeTheme.textSecondary)
    }

    private func toneCard(_ q: Question) -> some View {
        VStack(spacing: 28) {
            VStack(spacing: 10) {
                promptLabel("Which tone do you hear?")
                if let hint = q.hint, !hint.isEmpty {
                    Text(hint)
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundStyle(PracticeTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
            }
            audioCluster(q, size: 132)
            choiceGrid(q, columns: 2, showsTone: true)
        }
    }

    private func listeningCard(_ q: Question) -> some View {
        VStack(spacing: 28) {
            promptLabel("What did you hear?")
            audioCluster(q, size: 132)
            let hanziChoices = q.choices.contains { ChoiceButton.containsHanzi($0.label) }
            choiceGrid(q, columns: hanziChoices ? 2 : 1, showsTone: false)
        }
    }

    private func meaningCard(_ q: Question) -> some View {
        VStack(spacing: 24) {
            promptLabel("What does this mean?")
            VStack(spacing: 10) {
                Text(q.prompt)
                    .font(PracticeTheme.hanziFont)
                    .foregroundStyle(PracticeTheme.textPrimary)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.5)
                    .lineLimit(2)
                if let hint = q.hint, !hint.isEmpty {
                    Text(hint)
                        .font(.system(size: 17, weight: .medium, design: .rounded))
                        .foregroundStyle(PracticeTheme.textSecondary)
                }
                smallAudioRow(q)
            }
            .padding(.vertical, 26)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
            .glassCard()
            choiceGrid(q, columns: 1, showsTone: false)
        }
    }

    private func clozeCard(_ q: Question) -> some View {
        let blank = String(repeating: "＿", count: q.answer.count)
        let sentence = verdict == nil ? q.prompt : q.prompt.replacingOccurrences(of: blank, with: q.answer)
        return VStack(spacing: 24) {
            promptLabel("Fill in the blank")
            VStack(spacing: 12) {
                Text(sentence)
                    .font(.system(size: 30, weight: .semibold, design: .serif))
                    .foregroundStyle(PracticeTheme.textPrimary)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.opacity)
                if let hint = q.hint, !hint.isEmpty {
                    Text(hint)
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundStyle(PracticeTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                if q.audio != nil, verdict != nil {
                    smallAudioRow(q)
                }
            }
            .padding(.vertical, 24)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
            .glassCard()
            .animation(PracticeTheme.spring, value: verdict)
            choiceGrid(q, columns: 2, showsTone: false)
        }
    }

    private func typingCard(_ q: Question) -> some View {
        VStack(spacing: 22) {
            promptLabel("Type the pinyin")
            VStack(spacing: 10) {
                Text(q.prompt)
                    .font(PracticeTheme.hanziFont)
                    .foregroundStyle(PracticeTheme.textPrimary)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.5)
                    .lineLimit(2)
                if let hint = q.hint, !hint.isEmpty {
                    Text(hint)
                        .font(.system(size: 17, weight: .medium, design: .rounded))
                        .foregroundStyle(PracticeTheme.textSecondary)
                }
                smallAudioRow(q)
            }
            .padding(.vertical, 26)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
            .glassCard()

            VStack(spacing: 10) {
                typingField(q)
                    .modifier(ShakeEffect(animatableData: typingShakes))
                if let result = typingResult {
                    syllableChips(result)
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                } else {
                    Text("Type tones as numbers: ni3 hao3")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(PracticeTheme.textSecondary)
                }
            }

            if verdict == nil {
                PrimaryButton("Check", systemImage: "checkmark", gradient: gradient) {
                    submitTyping(q)
                }
                .opacity(trimmedTyped.isEmpty ? 0.45 : 1)
                .allowsHitTesting(!trimmedTyped.isEmpty)
                .keyboardShortcut(.defaultAction)
            }
        }
        .onAppear {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 450_000_000)
                if verdict == nil { typingFocused = true }
            }
        }
    }

    private var trimmedTyped: String { typedText.trimmingCharacters(in: .whitespacesAndNewlines) }

    @ViewBuilder
    private func typingField(_ q: Question) -> some View {
        let border: Color = {
            guard let v = verdict else { return typingFocused ? Color.white.opacity(0.35) : PracticeTheme.surfaceStroke }
            return color(for: v)
        }()
        let field = TextField("", text: $typedText, prompt: Text("pinyin…").foregroundColor(PracticeTheme.textSecondary.opacity(0.6)))
            .font(.system(size: 24, weight: .semibold, design: .rounded))
            .foregroundStyle(PracticeTheme.textPrimary)
            .multilineTextAlignment(.center)
            .textFieldStyle(.plain)
            .autocorrectionDisabled(true)
            .focused($typingFocused)
            .submitLabel(.done)
            .onSubmit { submitTyping(q) }
            .disabled(verdict != nil)
            .padding(.vertical, 16)
            .padding(.horizontal, 18)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(PracticeTheme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(border, lineWidth: verdict == nil ? 1 : 2)
            )
            .animation(PracticeTheme.snappy, value: typingFocused)
        #if os(iOS)
        field
            .textInputAutocapitalization(.never)
            .keyboardType(.asciiCapable)
        #else
        field
        #endif
    }

    private func syllableChips(_ result: TypingResult) -> some View {
        HStack(spacing: 8) {
            ForEach(Array(result.marks.enumerated()), id: \.offset) { _, mark in
                syllableChip(mark)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func syllableChip(_ mark: SyllableMark) -> some View {
        let tint: Color
        switch mark.status {
        case .correct: tint = PracticeTheme.correct
        case .wrongTone: tint = PracticeTheme.almost
        case .wrong, .missing, .extra: tint = PracticeTheme.wrong
        }
        let main = mark.expected?.marked ?? mark.typed?.marked ?? "?"
        let typed: String? = {
            guard mark.status != .correct else { return nil }
            if let t = mark.typed { return t.numbered }
            return "—"
        }()
        return VStack(spacing: 2) {
            Text(main)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .strikethrough(mark.status == .extra, color: tint)
                .foregroundStyle(tint)
            if let typed {
                Text(typed)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(PracticeTheme.textSecondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(tint.opacity(0.16)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(tint.opacity(0.5), lineWidth: 1))
    }

    // MARK: - Audio controls

    private func audioCluster(_ q: Question, size: CGFloat) -> some View {
        VStack(spacing: 16) {
            PlayAudioButton(size: size, gradient: gradient, isPlaying: isPlaying) {
                play(q, slow: false)
            }
            if q.audio != nil {
                slowButton(q)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func smallAudioRow(_ q: Question) -> some View {
        HStack(spacing: 10) {
            if q.audio != nil {
                Button {
                    play(q, slow: false)
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .symbolEffect(.variableColor.iterative, isActive: isPlaying)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(gradient))
                        .contentShape(Circle())
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Play audio")
                slowButton(q)
            }
        }
        .padding(.top, 4)
    }

    private func slowButton(_ q: Question) -> some View {
        Button {
            play(q, slow: true)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "tortoise.fill")
                Text("Slow")
            }
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .foregroundStyle(PracticeTheme.textSecondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(Capsule().fill(PracticeTheme.surface))
            .overlay(Capsule().strokeBorder(PracticeTheme.surfaceStroke, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("Play slowly")
    }

    // MARK: - Choices

    private func choiceGrid(_ q: Question, columns: Int, showsTone: Bool) -> some View {
        let gridColumns = Array(repeating: GridItem(.flexible(), spacing: 12), count: max(1, columns))
        return LazyVGrid(columns: gridColumns, spacing: 12) {
            ForEach(Array(q.choices.enumerated()), id: \.element.id) { index, choice in
                choiceButton(q, choice: choice, index: index, showsTone: showsTone)
            }
        }
        .allowsHitTesting(verdict == nil)
    }

    @ViewBuilder
    private func choiceButton(_ q: Question, choice: Choice, index: Int, showsTone: Bool) -> some View {
        let button = ChoiceButton(choice: choice, state: state(of: choice, in: q), showsTone: showsTone) {
            pick(choice, in: q)
        }
        if index < 9 {
            button.keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: [])
        } else {
            button
        }
    }

    private func state(of choice: Choice, in q: Question) -> ChoiceButton.ChoiceState {
        guard verdict != nil else { return .idle }
        if choice.id == q.answer { return selectedChoice == choice.id ? .selectedCorrect : .revealedCorrect }
        if choice.id == selectedChoice { return .selectedWrong }
        return .dimmed
    }

    // MARK: - Feedback panel

    private func color(for v: Verdict) -> Color {
        switch v {
        case .correct: return PracticeTheme.correct
        case .almost: return PracticeTheme.almost
        case .wrong: return PracticeTheme.wrong
        }
    }

    private func feedbackPanel(_ q: Question, verdict v: Verdict) -> some View {
        let tint = color(for: v)
        let title: String
        let symbol: String
        switch v {
        case .correct:
            title = ["Correct!", "Nice!", "Great job!", "Spot on!"][session.answers.count % 4]
            symbol = "checkmark.circle.fill"
        case .almost:
            title = "Almost — check the tones"
            symbol = "exclamationmark.circle.fill"
        case .wrong:
            title = "Not quite"
            symbol = "xmark.circle.fill"
        }
        let solid = LinearGradient(colors: [tint, tint.opacity(0.78)], startPoint: .topLeading, endPoint: .bottomTrailing)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(tint)
                    .symbolEffect(.bounce, value: session.answers.count)
                Text(title)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(tint)
                Spacer(minLength: 8)
                if earnedXP > 0 {
                    Text("+\(earnedXP) XP")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundStyle(PracticeTheme.almost)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(PracticeTheme.almost.opacity(0.16)))
                        .transition(.scale.combined(with: .opacity))
                }
            }

            if let typingResult, v != .correct {
                Text("Answer: \(typingResult.expected)")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(PracticeTheme.textPrimary)
            }

            if let reveal = q.reveal, !reveal.isEmpty {
                Text(reveal)
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundStyle(PracticeTheme.textPrimary.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 12) {
                if let onAddToDeck, let item = q.item {
                    let added = addedHanzi.contains(item.hanzi)
                    Button {
                        guard !added else { return }
                        onAddToDeck(item)
                        impactTick += 1
                        _ = withAnimation(PracticeTheme.spring) { addedHanzi.insert(item.hanzi) }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: added ? "checkmark" : "plus")
                            Text(added ? "Added ✓" : "Add to deck")
                        }
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(added ? PracticeTheme.correct : PracticeTheme.textPrimary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                        .background(Capsule().fill(PracticeTheme.surface))
                        .overlay(Capsule().strokeBorder(added ? PracticeTheme.correct.opacity(0.6) : PracticeTheme.surfaceStroke, lineWidth: 1))
                        .contentShape(Capsule())
                    }
                    .buttonStyle(PressableStyle())
                    .fixedSize()
                }
                PrimaryButton("Continue", systemImage: "arrow.right", gradient: solid) {
                    advance()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(maxWidth: 600)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 28, bottomLeadingRadius: 0, bottomTrailingRadius: 0,
                                   topTrailingRadius: 28, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    UnevenRoundedRectangle(topLeadingRadius: 28, bottomLeadingRadius: 0, bottomTrailingRadius: 0,
                                           topTrailingRadius: 28, style: .continuous)
                        .fill(tint.opacity(0.12))
                )
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(tint.opacity(0.7))
                        .frame(height: 2)
                        .clipShape(Capsule())
                        .padding(.horizontal, 40)
                }
                .ignoresSafeArea(edges: .bottom)
        )
        .frame(maxWidth: .infinity)
    }

    // MARK: - Actions

    @MainActor
    private func start() {
        didStart = true
        resetQuestionState()
        correctHanzi = []
        addedHanzi = []
        if usesTrainer {
            var t = ToneTrainer(stats: store.toneStats)
            let first = t.next()
            session = PracticeSession(mode: mode, questions: [first])
            trainer = t
        } else {
            trainer = nil
            session = PracticeSession(mode: mode, questions: initialQuestions)
        }
        if session.isFinished {
            finish()
        } else {
            autoplayCurrent()
        }
    }

    @MainActor
    private func restart() {
        speaker.stop()
        withAnimation(PracticeTheme.spring) {
            finalResult = nil
            start()
        }
    }

    @MainActor
    private func resetQuestionState() {
        selectedChoice = nil
        verdict = nil
        earnedXP = 0
        typedText = ""
        typingResult = nil
    }

    @MainActor
    private func pick(_ choice: Choice, in q: Question) {
        guard verdict == nil, session.current?.id == q.id else { return }
        selectionTick += 1
        let v: Verdict
        if q.kind == .tone, var t = trainer {
            v = t.answer(q, picked: choice.id)
            trainer = t
            store.toneStats = t.stats
        } else {
            v = PracticeSession.verdict(for: q, choice: choice.id)
        }
        selectedChoice = choice.id
        apply(v, given: choice.id, for: q)
    }

    @MainActor
    private func submitTyping(_ q: Question) {
        guard verdict == nil, session.current?.id == q.id, !trimmedTyped.isEmpty else { return }
        let result = PinyinDrill.grade(trimmedTyped, expected: q.answer, requireTones: store.requireTones)
        typingFocused = false
        withAnimation(PracticeTheme.spring) { typingResult = result }
        if result.verdict != .correct {
            withAnimation(.linear(duration: 0.42)) { typingShakes += 1 }
        }
        apply(result.verdict, given: trimmedTyped, for: q)
    }

    @MainActor
    private func apply(_ v: Verdict, given: String, for q: Question) {
        let earned = session.record(v, given: given)
        withAnimation(PracticeTheme.spring) {
            verdict = v
            earnedXP = earned
        }
        switch v {
        case .correct:
            successTick += 1
            if let hanzi = q.item?.hanzi, !correctHanzi.contains(hanzi) { correctHanzi.append(hanzi) }
        case .almost:
            impactTick += 1
            speakItem(q)
        case .wrong:
            errorTick += 1
            speakItem(q)
        }
    }

    @MainActor
    private func speakItem(_ q: Question) {
        guard let text = q.item?.hanzi ?? q.audio, !text.isEmpty else { return }
        speak(text, slow: false)
    }

    @MainActor
    private func advance() {
        guard verdict != nil else { return }
        speaker.stop()
        impactTick += 1
        withAnimation(PracticeTheme.spring) {
            if mode != .tones { session.requeueCurrentIfMissed() }
            if var t = trainer, session.index + 1 >= session.questions.count, session.answers.count < toneRounds {
                session.append(t.next())
                trainer = t
            }
            session.advance()
            resetQuestionState()
        }
        if session.isFinished {
            finish()
        } else {
            autoplayCurrent()
        }
    }

    @MainActor
    private func finish() {
        guard finalResult == nil else { return }
        speaker.stop()
        isPlaying = false
        let result = session.result()
        store.record(result, correctHanzi: correctHanzi)
        onFinish(result)
        if result.total > 0 && result.correct == result.total { successTick += 1 }
        withAnimation(PracticeTheme.spring.delay(0.05)) { finalResult = result }
    }

    // MARK: - Audio

    @MainActor
    private func autoplayCurrent() {
        guard let q = session.current, q.audio != nil else { return }
        switch q.kind {
        case .tone, .listening, .typing, .meaning: break
        case .cloze: return
        }
        let id = q.id
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 420_000_000)
            guard finalResult == nil, verdict == nil, session.current?.id == id else { return }
            play(q, slow: false)
        }
    }

    @MainActor
    private func play(_ q: Question, slow: Bool) {
        guard let text = q.audio, !text.isEmpty else { return }
        speak(text, slow: slow)
    }

    @MainActor
    private func speak(_ text: String, slow: Bool) {
        speaker.speak(text, slow: slow)
        playToken += 1
        let token = playToken
        withAnimation(PracticeTheme.snappy) { isPlaying = true }
        let seconds = (slow ? 0.9 : 0.6) + Double(text.count) * (slow ? 0.55 : 0.32)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            if token == playToken {
                withAnimation(PracticeTheme.snappy) { isPlaying = false }
            }
        }
    }
}

#if DEBUG
#Preview("Listening") {
    PracticeSessionView(
        mode: .listening,
        questions: ListeningQuiz(items: StarterWords.items).questions(count: 4, seed: 1),
        onAddToDeck: { _ in },
        onFinish: { _ in }
    )
}

#Preview("Tones") {
    PracticeSessionView(mode: .tones, questions: [], toneRounds: 5, onFinish: { _ in })
}

#Preview("Typing") {
    PracticeSessionView(
        mode: .pinyinTyping,
        questions: PinyinDrill(items: StarterWords.items).questions(count: 3, seed: 2),
        onFinish: { _ in }
    )
}
#endif
