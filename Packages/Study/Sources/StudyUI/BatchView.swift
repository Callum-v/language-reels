#if canImport(SwiftUI)
import SwiftUI
import StudyCore

/// One daily batch: words with audio, examples, flashcard buttons and "mark learned".
public struct BatchView: View {
    @ObservedObject var store: StudyStore
    let batch: WordBatch
    @State private var expanded: Set<Int> = []
    @State private var toast: String?
    @State private var successTick = 0
    @State private var tapTick = 0

    public init(store: StudyStore, batch: WordBatch) {
        self.store = store
        self.batch = batch
    }

    private var allInDeck: Bool {
        !batch.words.isEmpty && batch.words.allSatisfy { store.isInFlashcards($0) }
    }

    public var body: some View {
        ScrollView {
            if batch.words.isEmpty {
                StudyEmptyState(symbol: "tray", title: "Nothing here", message: "This batch has no words.")
                    .padding(.top, 60)
            } else {
                LazyVStack(alignment: .leading, spacing: StudyTheme.s3) {
                    header
                    ForEach(batch.words) { word in
                        WordCard(store: store,
                                 word: word,
                                 isOpen: expanded.contains(word.rank),
                                 toggle: { toggle(word) },
                                 add: { add(word) })
                    }
                    actions
                        .padding(.top, StudyTheme.s2)
                }
                .padding(StudyTheme.s4)
            }
        }
        .studyScreen("Day \(batch.index)")
        .overlay(alignment: .bottom) { toastView }
        .sensoryFeedback(.success, trigger: successTick)
        .sensoryFeedback(.impact(weight: .light), trigger: tapTick)
        .onAppear { store.refreshFlashcards() }
    }

    // MARK: Pieces

    private var header: some View {
        let learned = store.learnedCount(in: batch)
        let total = batch.words.count
        let range: String = {
            guard let first = batch.words.first, let last = batch.words.last else { return "" }
            return "Words #\(first.rank)–\(last.rank)"
        }()
        return VStack(alignment: .leading, spacing: StudyTheme.s2) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: range)
                    .font(StudyTheme.caption)
                    .foregroundStyle(StudyTheme.textSecondary)
                Spacer()
                Text(verbatim: "\(learned)/\(total) learned")
                    .font(StudyTheme.caption.monospacedDigit())
                    .foregroundStyle(store.isComplete(batch) ? StudyTheme.correct : StudyTheme.textSecondary)
            }
            StudyProgressBar(value: total == 0 ? 0 : Double(learned) / Double(total),
                             tint: store.isComplete(batch) ? StudyTheme.correct : StudyTheme.accent)
            Text("Tap a word to hear it. Open the arrow for an example sentence.")
                .font(StudyTheme.caption)
                .foregroundStyle(StudyTheme.textTertiary)
        }
        .padding(.bottom, StudyTheme.s1)
    }

    private var actions: some View {
        VStack(spacing: StudyTheme.s3) {
            if store.hasFlashcards {
                Button {
                    let n = store.addAllToFlashcards(batch.words)
                    if n > 0 { successTick += 1 }
                    show(n == 0 ? "All already in flashcards" : "Added \(n) to flashcards ✓")
                } label: {
                    Label(allInDeck ? "All \(batch.words.count) in flashcards ✓" : "Add all \(batch.words.count) to flashcards",
                          systemImage: allInDeck ? "checkmark.rectangle.stack.fill" : "rectangle.stack.badge.plus")
                }
                .buttonStyle(StudySecondaryButtonStyle())
                .disabled(allInDeck)
                .opacity(allInDeck ? 0.6 : 1)
            }

            let complete = store.isComplete(batch)
            Button {
                withAnimation(StudyTheme.spring) { store.markLearned(batch) }
                successTick += 1
                show("Day \(batch.index) learned ✓")
            } label: {
                Label(complete ? "Day \(batch.index) learned" : "Mark day learned",
                      systemImage: complete ? "checkmark.seal.fill" : "checkmark.seal")
            }
            .buttonStyle(StudyPrimaryButtonStyle())
            .disabled(complete)
            .opacity(complete ? 0.6 : 1)
        }
    }

    @ViewBuilder
    private var toastView: some View {
        if let toast {
            Text(verbatim: toast)
                .font(StudyTheme.headline)
                .foregroundStyle(StudyTheme.textPrimary)
                .padding(.horizontal, 18).padding(.vertical, 11)
                .background(Capsule().fill(.ultraThinMaterial))
                .overlay(Capsule().strokeBorder(StudyTheme.surfaceStroke))
                .padding(.bottom, 24)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .accessibilityAddTraits(.isStaticText)
        }
    }

    // MARK: Actions

    private func toggle(_ word: Word) {
        tapTick += 1
        withAnimation(StudyTheme.spring) {
            if expanded.contains(word.rank) { expanded.remove(word.rank) } else { expanded.insert(word.rank) }
        }
    }

    private func add(_ word: Word) {
        if store.addToFlashcards(word) {
            successTick += 1
            show("Added \(word.hanzi) ✓")
        }
    }

    private func show(_ message: String) {
        withAnimation(StudyTheme.spring) { toast = message }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            withAnimation(.easeOut(duration: 0.25)) { if toast == message { toast = nil } }
        }
    }
}

/// A single word: big hanzi, tone-coloured pinyin, meaning, example and add button.
struct WordCard: View {
    @ObservedObject var store: StudyStore
    let word: Word
    let isOpen: Bool
    let toggle: () -> Void
    let add: () -> Void

    var body: some View {
        let learned = store.isLearned(word)
        VStack(alignment: .leading, spacing: StudyTheme.s3) {
            HStack(alignment: .center, spacing: StudyTheme.s4) {
                Button { StudySpeaker.shared.speak(word.hanzi) } label: {
                    HStack(alignment: .center, spacing: StudyTheme.s4) {
                        Text(verbatim: word.hanzi)
                            .font(StudyTheme.hanzi(word.hanzi.count > 2 ? 34 : 44))
                            .foregroundStyle(StudyTheme.textPrimary)
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                            .frame(minWidth: 64, alignment: .leading)
                        VStack(alignment: .leading, spacing: 4) {
                            ToneText(pinyin: word.pinyin, font: .system(size: 19, weight: .semibold, design: .rounded))
                            Text(verbatim: word.english)
                                .font(StudyTheme.body)
                                .foregroundStyle(StudyTheme.textSecondary)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                            HStack(spacing: 6) {
                                Chip(text: word.pos)
                                if let hsk = word.hsk { Chip(text: "HSK \(hsk)", color: StudyTheme.gold) }
                                if learned { Chip(text: "Learned", color: StudyTheme.correct) }
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(StudyPressableStyle())
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Text(verbatim: "\(word.hanzi), \(word.pinyin), \(word.english)"))
                .accessibilityHint(Text("Plays pronunciation"))

                VStack(spacing: StudyTheme.s2) {
                    if store.hasFlashcards { addButton }
                    if word.example != nil {
                        Button(action: toggle) {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 14, weight: .semibold))
                                .rotationEffect(.degrees(isOpen ? 180 : 0))
                                .foregroundStyle(StudyTheme.textSecondary)
                                .frame(width: 32, height: 32)
                                .background(Circle().fill(StudyTheme.surfaceHigh))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(isOpen ? "Hide example" : "Show example"))
                    }
                }
            }

            if isOpen, let ex = word.example {
                Button { StudySpeaker.shared.speak(ex.hanzi) } label: {
                    HStack(alignment: .top, spacing: StudyTheme.s3) {
                        Image(systemName: "speaker.wave.2.fill")
                            .foregroundStyle(StudyTheme.accent)
                            .padding(.top, 3)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(verbatim: ex.hanzi)
                                .font(StudyTheme.hanzi(21))
                                .foregroundStyle(StudyTheme.textPrimary)
                            ToneText(pinyin: ex.pinyin, font: .system(.subheadline, design: .rounded, weight: .medium))
                            Text(verbatim: ex.english)
                                .font(.system(.subheadline, design: .rounded).italic())
                                .foregroundStyle(StudyTheme.textSecondary)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(StudyTheme.s3)
                    .studyCard(radius: 14, fill: StudyTheme.surfaceHigh)
                    .contentShape(Rectangle())
                }
                .buttonStyle(StudyPressableStyle())
                .accessibilityElement(children: .combine)
                .accessibilityHint(Text("Plays the example sentence"))
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(StudyTheme.s4)
        .studyCard()
        .overlay(alignment: .leading) {
            if learned {
                Capsule().fill(StudyTheme.correct).frame(width: 3).padding(.vertical, 18)
                    .accessibilityHidden(true)
            }
        }
    }

    @ViewBuilder
    private var addButton: some View {
        if store.isInFlashcards(word) {
            Text("Added ✓")
                .font(.system(.caption, design: .rounded, weight: .bold))
                .foregroundStyle(StudyTheme.correct)
                .padding(.horizontal, 10).padding(.vertical, 7)
                .background(Capsule().fill(StudyTheme.correct.opacity(0.15)))
                .accessibilityLabel(Text("Already in flashcards"))
        } else {
            Button(action: add) {
                Label("Add", systemImage: "plus")
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 10).padding(.vertical, 7)
                    .background(Capsule().fill(StudyTheme.accentGradient))
            }
            .buttonStyle(StudyPressableStyle())
            .accessibilityLabel(Text("Add \(word.hanzi) to flashcards"))
        }
    }
}
#endif
