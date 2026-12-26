#if canImport(SwiftUI)
import SwiftUI
import StudyCore

/// Entry point: Words (first 100/500/1000) and Grammar sections.
public struct StudyHomeView: View {
    @StateObject private var store: StudyStore
    private let embedsInNavigationStack: Bool
    /// Optional host-app content shown at the top of the home list (inside the NavigationStack).
    private let extra: AnyView?

    /// - Parameter embedsInNavigationStack: pass `false` when pushing this view
    ///   inside an existing `NavigationStack` (e.g. from a `NavigationLink`).
    @MainActor
    public init(library: StudyLibrary,
                sink: (any StudyFlashcardSink)? = nil,
                storage: any ProgressStorage = UserDefaultsProgressStorage(),
                embedsInNavigationStack: Bool = true) {
        _store = StateObject(wrappedValue: StudyStore(library: library, sink: sink, storage: storage))
        self.embedsInNavigationStack = embedsInNavigationStack
        self.extra = nil
    }

    /// Loads the bundled library itself and shows an error state if that fails (no `try!`).
    @MainActor
    public init(sink: (any StudyFlashcardSink)? = nil,
                storage: any ProgressStorage = UserDefaultsProgressStorage(),
                embedsInNavigationStack: Bool = true) {
        _store = StateObject(wrappedValue: StudyStore(bundledWithSink: sink, storage: storage))
        self.embedsInNavigationStack = embedsInNavigationStack
        self.extra = nil
    }

    @MainActor
    public init(store: StudyStore, embedsInNavigationStack: Bool = true, extra: AnyView? = nil) {
        _store = StateObject(wrappedValue: store)
        self.embedsInNavigationStack = embedsInNavigationStack
        self.extra = extra
    }

    public var body: some View {
        Group {
            if embedsInNavigationStack {
                NavigationStack { content }
            } else {
                content
            }
        }
        .preferredColorScheme(.dark)
        .tint(StudyTheme.accent)
    }

    @ViewBuilder
    private var content: some View {
        if let error = store.loadError {
            ScrollView {
                StudyEmptyState(symbol: "exclamationmark.triangle.fill",
                                title: "Couldn't load lessons",
                                message: "The study content failed to load. Please reinstall or update the app.\n\(error)")
                    .padding(.top, 60)
            }
            .studyScreen("Study")
        } else {
            List {
                if let extra {
                    Section { extra }
                }
                if !store.library.words.isEmpty {
                    Section { hero }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                }

                Section {
                    if store.library.words.isEmpty {
                        Text("No words available.")
                            .font(StudyTheme.body)
                            .foregroundStyle(StudyTheme.textSecondary)
                    }
                    ForEach(WordTier.allCases) { tier in
                        NavigationLink {
                            WordTierView(store: store, initialTier: tier)
                        } label: {
                            tierRow(tier)
                        }
                    }
                } header: {
                    sectionHeader("Words to memorise")
                }
                .studyRow()

                Section {
                    NavigationLink {
                        GrammarListView(store: store)
                    } label: {
                        grammarRow
                    }
                } header: {
                    sectionHeader("Grammar")
                }
                .studyRow()
            }
            .studyScreen("Study")
        }
    }

    // MARK: Hero

    private var hero: some View {
        let next = store.nextBatch(for: .first1000)
        let fraction = store.fraction(for: .first1000)
        return VStack(alignment: .leading, spacing: StudyTheme.s4) {
            HStack(spacing: StudyTheme.s4) {
                StudyProgressRing(value: fraction, tint: StudyTheme.accent, lineWidth: 7)
                    .frame(width: 72, height: 72)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Your 1000 words")
                        .font(StudyTheme.title)
                        .foregroundStyle(StudyTheme.textPrimary)
                    Text("\(store.learnedCount(for: .first1000)) learned · 10 new words a day")
                        .font(StudyTheme.caption)
                        .foregroundStyle(StudyTheme.textSecondary)
                }
                Spacer(minLength: 0)
            }
            if let next {
                NavigationLink {
                    BatchView(store: store, batch: next)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "play.fill")
                        Text("Continue · Day \(next.index)")
                    }
                }
                .buttonStyle(StudyPrimaryButtonStyle())
            } else {
                Label("All 1000 words learned", systemImage: "checkmark.seal.fill")
                    .font(StudyTheme.headline)
                    .foregroundStyle(StudyTheme.gold)
            }
        }
        .padding(StudyTheme.s4 + 2)
        .background(
            RoundedRectangle(cornerRadius: StudyTheme.radius, style: .continuous)
                .fill(LinearGradient(colors: [StudyTheme.surfaceHigh, StudyTheme.surface],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(
            RoundedRectangle(cornerRadius: StudyTheme.radius, style: .continuous)
                .strokeBorder(StudyTheme.surfaceStroke)
        )
    }

    // MARK: Rows

    private func tierRow(_ tier: WordTier) -> some View {
        let total = store.library.words(for: tier).count
        let learned = store.learnedCount(for: tier)
        let fraction = store.fraction(for: tier)
        return HStack(spacing: StudyTheme.s3 + 2) {
            StudyProgressRing(value: fraction, tint: fraction >= 1 ? StudyTheme.correct : StudyTheme.accent)
                .frame(width: 46, height: 46)
            VStack(alignment: .leading, spacing: 3) {
                Text(tier.title)
                    .font(StudyTheme.headline)
                    .foregroundStyle(StudyTheme.textPrimary)
                Text("\(learned) of \(total) learned")
                    .font(StudyTheme.caption)
                    .foregroundStyle(StudyTheme.textSecondary)
            }
            Spacer(minLength: 0)
            if fraction >= 1 {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(StudyTheme.correct)
                    .accessibilityLabel(Text("Complete"))
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }

    private var grammarRow: some View {
        let lessons = store.library.lessons
        let done = lessons.filter { store.bestScore($0) != nil }.count
        let fraction = lessons.isEmpty ? 0 : Double(done) / Double(lessons.count)
        let subtitle: String = lessons.isEmpty ? "No lessons available" : "\(done) of \(lessons.count) lessons quizzed"
        return HStack(spacing: StudyTheme.s3 + 2) {
            ZStack {
                StudyProgressRing(value: fraction, tint: StudyTheme.grammarTint, showsPercent: false)
                Image(systemName: "text.word.spacing")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(StudyTheme.grammarTint)
            }
            .frame(width: 46, height: 46)
            VStack(alignment: .leading, spacing: 3) {
                Text("How sentences work")
                    .font(StudyTheme.headline)
                    .foregroundStyle(StudyTheme.textPrimary)
                Text(subtitle)
                    .font(StudyTheme.caption)
                    .foregroundStyle(StudyTheme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(verbatim: text.uppercased())
            .font(.system(.caption, design: .rounded, weight: .bold))
            .tracking(0.8)
            .foregroundStyle(StudyTheme.textTertiary)
    }
}
#endif
