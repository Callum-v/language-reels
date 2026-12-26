import SwiftUI
import PracticeCore

/// The most recent reel the user watched, for the clip quiz.
public struct RecentClip: Hashable, Sendable {
    public var title: String
    public var words: [ClipWord]

    public init(title: String, words: [ClipWord]) {
        self.title = title
        self.words = words
    }
}

/// One launch of a practice session (drives the full-screen cover).
private struct HubLaunch: Identifiable {
    let id = UUID()
    let mode: PracticeMode
    let questions: [Question]
}

/// Builds questions for a mode. Shared by the hub and the clip prompt.
@MainActor
private enum HubQuestions {
    static func make(_ mode: PracticeMode, items: [PracticeItem], clip: RecentClip?, store: PracticeStore) -> [Question] {
        switch mode {
        case .tones:
            return []
        case .listening:
            return ListeningQuiz(items: items).questions(count: 10,
                                                         answering: store.listenWithHanzi ? .hanzi : .meaning,
                                                         priority: store.weakWords)
        case .pinyinTyping:
            return PinyinDrill(items: items, requireTones: store.requireTones).questions(count: 10)
        case .clipQuiz:
            guard let clip else { return [] }
            return ClipQuiz(clipTitle: clip.title, words: clip.words).questions(count: 6)
        }
    }
}

// MARK: - Hub

/// Entry screen for all practice modes.
@MainActor
public struct PracticeHubView: View {
    private let items: [PracticeItem]
    private let recentClip: RecentClip?
    private let storeOverride: PracticeStore?
    private let speaker: (any PracticeSpeaking)?
    private let onAddToDeck: ((PracticeItem) -> Void)?
    private let onFinish: (PracticeResult) -> Void

    @State private var launch: HubLaunch?
    @State private var showSettings = false
    @State private var appeared = false

    public init(items: [PracticeItem],
                recentClip: RecentClip? = nil,
                store: PracticeStore? = nil,
                speaker: (any PracticeSpeaking)? = nil,
                onAddToDeck: ((PracticeItem) -> Void)? = nil,
                onFinish: @escaping (PracticeResult) -> Void = { _ in }) {
        self.items = items
        self.recentClip = recentClip
        self.storeOverride = store
        self.speaker = speaker
        self.onAddToDeck = onAddToDeck
        self.onFinish = onFinish
    }

    private var store: PracticeStore { storeOverride ?? PracticeStore.shared }

    private var clipPlayable: Bool {
        guard let recentClip else { return false }
        return ClipQuiz(clipTitle: recentClip.title, words: recentClip.words).isPlayable
    }

    /// Weak tones → tone trainer; otherwise listening when there are enough words.
    private var recommended: PracticeMode {
        if let overall = store.toneStats.overallAccuracy, overall < 0.8 { return .tones }
        if !isLocked(.listening) && ListeningQuiz(items: items).isPlayable { return .listening }
        return .tones
    }

    private var recommendationReason: String {
        switch recommended {
        case .tones:
            if let pair = store.toneStats.worstPair {
                return "Sharpen your \(ToneStatsCard.ordinal(pair.0)) vs \(ToneStatsCard.ordinal(pair.1)) tones"
            }
            if store.toneStats.overallAccuracy == nil { return "Start by training your ear for tones" }
            return "Your tones need a little love today"
        case .listening:
            let weak = store.weakWords.filter { w in items.contains { $0.hanzi == w } }.count
            return weak > 0 ? "\(weak) tricky word\(weak == 1 ? "" : "s") queued up first" : "Hear your saved words in context"
        case .pinyinTyping:
            return "Type what you hear"
        case .clipQuiz:
            return "Words from your last reel"
        }
    }

    private func isLocked(_ mode: PracticeMode) -> Bool {
        if mode == .clipQuiz { return !clipPlayable }
        return items.count < mode.minimumItems
    }

    private func lockMessage(_ mode: PracticeMode) -> String {
        if mode == .clipQuiz { return "Watch a reel first" }
        let n = max(0, mode.minimumItems - items.count)
        return "Save \(n) more word\(n == 1 ? "" : "s")"
    }

    private func start(_ mode: PracticeMode) {
        guard !isLocked(mode) else { return }
        let questions = HubQuestions.make(mode, items: items, clip: recentClip, store: store)
        if mode != .tones && questions.isEmpty { return }
        launch = HubLaunch(mode: mode, questions: questions)
    }

    public var body: some View {
        ZStack {
            PracticeBackground(mode: recommended)

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                        .staggered(appeared, index: 0)

                    if !store.recent.isEmpty {
                        summaryStrip
                            .staggered(appeared, index: 1)
                    }

                    heroCard
                        .staggered(appeared, index: 2)

                    VStack(alignment: .leading, spacing: 12) {
                        sectionTitle("All modes")
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                            ForEach(Array(PracticeMode.allCases.enumerated()), id: \.element) { index, mode in
                                modeCard(mode)
                                    .staggered(appeared, index: 3 + index)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        sectionTitle("Your ear")
                        ToneStatsCard(stats: store.toneStats)
                    }
                    .staggered(appeared, index: 8)

                    settingsRow
                        .staggered(appeared, index: 9)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 40)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { appeared = true }
        .sheet(isPresented: $showSettings) {
            PracticeSettingsSheet(store: store)
                .presentationDetents([.medium])
        }
        .practiceCover(item: $launch) { launch in
            PracticeSessionView(mode: launch.mode,
                                questions: launch.questions,
                                store: store,
                                speaker: speaker,
                                onAddToDeck: onAddToDeck,
                                onFinish: onFinish)
        }
        .sensoryFeedback(.selection, trigger: launch?.id)
    }

    // MARK: Sections

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Practice")
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .foregroundStyle(PracticeTheme.textPrimary)
                Text(items.isEmpty
                     ? "Save words from reels to unlock more modes"
                     : "\(items.count) saved word\(items.count == 1 ? "" : "s") ready to review")
                    .font(.subheadline)
                    .foregroundStyle(PracticeTheme.textSecondary)
            }
            Spacer()
            Button {
                showSettings = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(PracticeTheme.textPrimary)
                    .frame(width: 42, height: 42)
                    .glassCard(radius: 21)
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("Practice settings")
        }
    }

    private var summaryStrip: some View {
        let recent = store.recent
        let totalXP = recent.reduce(0) { $0 + $1.xp }
        let avg = recent.isEmpty ? 0 : recent.reduce(0.0) { $0 + $1.accuracy } / Double(recent.count)
        let stars = recent.reduce(0) { $0 + $1.stars }
        return HStack(spacing: 0) {
            summaryItem(value: "\(recent.count)", label: "Sessions", symbol: "calendar", tint: Color(red: 0.42, green: 0.70, blue: 1.0))
            divider
            summaryItem(value: "\(totalXP)", label: "XP", symbol: "bolt.fill", tint: PracticeTheme.almost)
            divider
            summaryItem(value: ToneStatsCard.percent(avg), label: "Avg accuracy", symbol: "target", tint: PracticeTheme.correct)
            divider
            summaryItem(value: "\(stars)", label: "Stars", symbol: "star.fill", tint: Color(red: 1.0, green: 0.80, blue: 0.30))
        }
        .padding(.vertical, 14)
        .glassCard(radius: 18)
    }

    private var divider: some View {
        Rectangle().fill(Color.white.opacity(0.08)).frame(width: 1, height: 30)
    }

    private func summaryItem(value: String, label: String, symbol: String, tint: Color) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(tint)
                Text(value)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(PracticeTheme.textPrimary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Text(label)
                .font(.caption2)
                .foregroundStyle(PracticeTheme.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }

    private var heroCard: some View {
        let mode = recommended
        return Button {
            start(mode)
        } label: {
            ZStack(alignment: .topTrailing) {
                PracticeTheme.gradient(mode)
                // Soft highlight for depth.
                Circle()
                    .fill(Color.white.opacity(0.16))
                    .frame(width: 220, height: 220)
                    .blur(radius: 30)
                    .offset(x: 70, y: -90)
                Image(systemName: mode.symbol)
                    .font(.system(size: 110, weight: .bold))
                    .foregroundStyle(Color.white.opacity(0.14))
                    .rotationEffect(.degrees(-12))
                    .offset(x: 18, y: 10)

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                        Text("DAILY MIX")
                    }
                    .font(.caption.weight(.heavy))
                    .tracking(1.2)
                    .foregroundStyle(Color.white.opacity(0.9))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color.black.opacity(0.18)))

                    Spacer(minLength: 0)

                    Text(mode.title)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(recommendationReason)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.white.opacity(0.85))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 8) {
                        Image(systemName: "play.fill")
                        Text("Start")
                    }
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color.black.opacity(0.85))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Color.white))
                    .padding(.top, 4)
                }
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
            .frame(height: 220)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
            .shadow(color: Color.black.opacity(0.35), radius: 20, y: 10)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("Daily mix: \(mode.title). \(recommendationReason)")
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.title3.weight(.bold))
            .foregroundStyle(PracticeTheme.textPrimary)
    }

    private func modeCard(_ mode: PracticeMode) -> some View {
        let locked = isLocked(mode)
        let bestStars = store.best(for: mode)?.stars
        let subtitle: String = {
            if mode == .clipQuiz {
                if let recentClip { return "“\(recentClip.title)”" }
                return "Watch a reel first"
            }
            return mode.subtitle
        }()
        return Button {
            start(mode)
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(PracticeTheme.gradient(mode))
                            .shadow(color: Color.black.opacity(0.3), radius: 6, y: 3)
                        Image(systemName: mode.symbol)
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 46, height: 46)
                    .saturation(locked ? 0.2 : 1)

                    Spacer()

                    if locked {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(PracticeTheme.textSecondary)
                            .padding(7)
                            .background(Circle().fill(Color.white.opacity(0.08)))
                    } else if let bestStars {
                        StarStrip(filled: bestStars)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(mode.title)
                        .font(.headline)
                        .foregroundStyle(PracticeTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(PracticeTheme.textSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                if locked {
                    Text(lockMessage(mode))
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(PracticeTheme.almost)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(PracticeTheme.almost.opacity(0.14)))
                } else {
                    HStack(spacing: 4) {
                        Text("Play")
                        Image(systemName: "arrow.right")
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(PracticeTheme.textPrimary.opacity(0.85))
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 186, alignment: .topLeading)
            .glassCard()
            .opacity(locked ? 0.6 : 1)
        }
        .buttonStyle(PressableStyle())
        .disabled(locked)
        .accessibilityLabel(locked ? "\(mode.title), locked. \(lockMessage(mode))" : "\(mode.title). \(subtitle)")
    }

    private var settingsRow: some View {
        Button {
            showSettings = true
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(PracticeTheme.textPrimary)
                    .frame(width: 36, height: 36)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.08)))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Practice settings")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(PracticeTheme.textPrimary)
                    Text("\(store.requireTones ? "Tones required" : "Tones optional") · Listening in \(store.listenWithHanzi ? "characters" : "English")")
                        .font(.caption)
                        .foregroundStyle(PracticeTheme.textSecondary)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(PracticeTheme.textSecondary)
            }
            .padding(14)
            .glassCard(radius: 18)
        }
        .buttonStyle(PressableStyle())
    }
}

/// Compact row of three small stars.
private struct StarStrip: View {
    let filled: Int
    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: i < filled ? "star.fill" : "star")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(i < filled ? Color(red: 1.0, green: 0.80, blue: 0.30) : Color.white.opacity(0.25))
            }
        }
        .accessibilityLabel("Best: \(filled) of 3 stars")
    }
}

// MARK: - Settings

/// Toggles for practice preferences. Takes `@Bindable` so the @Observable store can drive toggles.
struct PracticeSettingsSheet: View {
    @Bindable var store: PracticeStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            PracticeTheme.background.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("Settings")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(PracticeTheme.textPrimary)
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(PracticeTheme.textPrimary)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(Color.white.opacity(0.1)))
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityLabel("Close")
                }
                PracticeSettingsToggles(store: store)
                Spacer(minLength: 0)
            }
            .padding(20)
        }
        .preferredColorScheme(.dark)
    }
}

/// The two toggles, reusable inline or in a sheet.
struct PracticeSettingsToggles: View {
    @Bindable var store: PracticeStore

    var body: some View {
        VStack(spacing: 0) {
            toggleRow(isOn: $store.requireTones,
                      symbol: "textformat.abc",
                      title: "Require tones when typing",
                      detail: "Off: “ni hao” counts as “nǐ hǎo”")
            Divider().overlay(Color.white.opacity(0.06)).padding(.leading, 56)
            toggleRow(isOn: $store.listenWithHanzi,
                      symbol: "character.textbox",
                      title: "Listening answers in characters",
                      detail: "Pick 汉字 instead of English meanings")
        }
        .padding(.vertical, 4)
        .glassCard(radius: 18)
    }

    private func toggleRow(isOn: Binding<Bool>, symbol: String, title: String, detail: String) -> some View {
        Toggle(isOn: isOn) {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(PracticeTheme.textPrimary)
                    .frame(width: 30, height: 30)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.white.opacity(0.08)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(PracticeTheme.textPrimary)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(PracticeTheme.textSecondary)
                }
            }
        }
        .toggleStyle(.switch)
        .tint(PracticeTheme.correct)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
}

// MARK: - Clip prompt

/// Compact "quiz yourself on this reel" card, for the end of a reel.
@MainActor
public struct ClipQuizPrompt: View {
    private let clip: RecentClip
    private let storeOverride: PracticeStore?
    private let onAddToDeck: ((PracticeItem) -> Void)?
    private let onFinish: (PracticeResult) -> Void

    @State private var launch: HubLaunch?

    public init(clip: RecentClip,
                store: PracticeStore? = nil,
                onAddToDeck: ((PracticeItem) -> Void)? = nil,
                onFinish: @escaping (PracticeResult) -> Void = { _ in }) {
        self.clip = clip
        self.storeOverride = store
        self.onAddToDeck = onAddToDeck
        self.onFinish = onFinish
    }

    private var store: PracticeStore { storeOverride ?? PracticeStore.shared }
    private var quiz: ClipQuiz { ClipQuiz(clipTitle: clip.title, words: clip.words) }

    public var body: some View {
        let quiz = self.quiz
        let playable = quiz.isPlayable
        let count = quiz.words.count
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(PracticeTheme.gradient(.clipQuiz))
                Image(systemName: PracticeMode.clipQuiz.symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text("Quiz yourself on “\(clip.title)”")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(PracticeTheme.textPrimary)
                    .lineLimit(1)
                Text(playable ? "\(count) word\(count == 1 ? "" : "s") · about a minute" : "Not enough words in this reel")
                    .font(.caption)
                    .foregroundStyle(PracticeTheme.textSecondary)
            }

            Spacer(minLength: 8)

            Button {
                let questions = HubQuestions.make(.clipQuiz, items: [], clip: clip, store: store)
                guard !questions.isEmpty else { return }
                launch = HubLaunch(mode: .clipQuiz, questions: questions)
            } label: {
                Text("Start")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(PracticeTheme.gradient(.clipQuiz)))
            }
            .buttonStyle(PressableStyle())
            .disabled(!playable)
            .opacity(playable ? 1 : 0.45)
        }
        .padding(12)
        .glassCard(radius: 20)
        .practiceCover(item: $launch) { launch in
            PracticeSessionView(mode: launch.mode,
                                questions: launch.questions,
                                store: store,
                                onAddToDeck: onAddToDeck,
                                onFinish: onFinish)
        }
    }
}

// MARK: - Helpers

private extension View {
    /// Fade-and-rise entrance, staggered by index.
    func staggered(_ visible: Bool, index: Int) -> some View {
        self
            .opacity(visible ? 1 : 0)
            .offset(y: visible ? 0 : 18)
            .animation(.spring(response: 0.5, dampingFraction: 0.82).delay(Double(index) * 0.05), value: visible)
    }
}

#if DEBUG
private let previewClip = RecentClip(title: "Ordering coffee in Shanghai", words: [
    ClipWord(hanzi: "咖啡", pinyin: "kā fēi", english: "coffee", sentence: "我要一杯咖啡。", sentenceEnglish: "I'd like a cup of coffee.", hsk: 2),
    ClipWord(hanzi: "杯", pinyin: "bēi", english: "cup", sentence: "我要一杯咖啡。", sentenceEnglish: "I'd like a cup of coffee.", hsk: 1),
    ClipWord(hanzi: "热", pinyin: "rè", english: "hot", sentence: "要热的吗？", sentenceEnglish: "Do you want it hot?", hsk: 1),
])

#Preview("Hub") {
    PracticeHubView(items: StarterWords.items, recentClip: previewClip)
}

#Preview("Hub · empty deck") {
    PracticeHubView(items: [])
}

#Preview("Clip prompt") {
    ClipQuizPrompt(clip: previewClip)
        .padding()
        .frame(maxHeight: .infinity)
        .background(PracticeTheme.background)
        .preferredColorScheme(.dark)
}
#endif
