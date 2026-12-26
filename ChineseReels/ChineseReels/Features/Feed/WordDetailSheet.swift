import SwiftUI
import IncentivesCore
import IncentivesUI
import DiscoverCore
import DiscoverUI

/// Details for one tapped word, with "Add to flashcards".
struct WordDetailSheet: View {
    let word: Word
    let segment: Segment?
    let clip: Clip?

    @Environment(DeckStore.self) private var deck
    @Environment(ProgressStore.self) private var progress
    @Environment(IncentivesStore.self) private var incentives
    @Environment(DiscoverStore.self) private var discover
    @Environment(\.dismiss) private var dismiss
    @State private var justAdded = false
    @State private var pulse = false
    @State private var showStrokes = false

    private var inDeck: Bool { deck.contains(word.hanzi) }
    private var entry: DictEntry? { word.dictEntry }
    private var hskLevel: Int? { word.hsk ?? entry?.hsk }
    private var primaryGloss: String { word.english ?? entry?.gloss ?? "" }
    private var pinyinText: String { word.pinyin ?? entry?.pinyin ?? "" }
    /// Dictionary senses, excluding ones that just repeat the primary gloss.
    private var senses: [String] {
        Array((entry?.senses ?? []).filter { $0 != primaryGloss }.prefix(6))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.s4) {
                header
                hero
                if !senses.isEmpty { sensesCard }
                if let segment { exampleCard(segment) }
                addButton
                strokeOrderButton
            }
            .padding(Theme.s5)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Theme.bg.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.bg)
        .preferredColorScheme(.dark)
        .onAppear { progress.award(.wordLookedUp) }
        .sheet(isPresented: $showStrokes) {
            CharacterStudySheet(word: word.hanzi,
                                pinyin: pinyinText.isEmpty ? nil : pinyinText,
                                english: primaryGloss.isEmpty ? nil : primaryGloss,
                                speak: { Speaker.shared.speak($0) })
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            if let hsk = hskLevel {
                Text("HSK \(hsk)")
                    .font(Theme.caption.bold())
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(Theme.gold.opacity(0.16)))
                    .overlay(Capsule().stroke(Theme.gold.opacity(0.5), lineWidth: 1))
                    .foregroundStyle(Theme.gold)
            }
            Spacer()
            Button { Haptics.tap(); dismiss() } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(Theme.textTertiary)
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("Close")
        }
    }

    private var hero: some View {
        VStack(spacing: Theme.s2) {
            if !pinyinText.isEmpty {
                ToneText(pinyin: pinyinText, size: 20)
            }
            HStack(spacing: Theme.s3) {
                Text(word.hanzi)
                    .font(Theme.hanzi(64))
                    .foregroundStyle(Theme.textPrimary)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Button {
                    Speaker.shared.speak(word.hanzi)
                    pulse = true
                    Task {
                        try? await Task.sleep(for: .milliseconds(600))
                        pulse = false
                    }
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.title3)
                        .foregroundStyle(Theme.accent)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Theme.accentSoft))
                        .scaleEffect(pulse ? 1.2 : 1.0)
                        .overlay(
                            Circle()
                                .stroke(Theme.accent.opacity(pulse ? 0 : 0.5), lineWidth: 2)
                                .scaleEffect(pulse ? 1.7 : 1.0)
                        )
                        .animation(.spring(response: 0.35, dampingFraction: 0.5), value: pulse)
                        .symbolEffect(.variableColor.iterative, value: pulse)
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Play pronunciation")
            }
            Text(primaryGloss)
                .font(Theme.headline)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private var sensesCard: some View {
        VStack(alignment: .leading, spacing: Theme.s2) {
            Text("DICTIONARY")
                .font(Theme.caption.bold())
                .tracking(1)
                .foregroundStyle(Theme.textTertiary)
            ForEach(Array(senses.enumerated()), id: \.offset) { i, sense in
                HStack(alignment: .firstTextBaseline, spacing: Theme.s2) {
                    Text("\(i + 1)")
                        .font(Theme.caption.bold())
                        .foregroundStyle(Theme.accent)
                        .frame(width: 16, alignment: .trailing)
                    Text(sense)
                        .font(Theme.body)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.s4)
        .cardStyle()
    }

    private func exampleCard(_ segment: Segment) -> some View {
        Button {
            Speaker.shared.speak(segment.text)
        } label: {
            VStack(alignment: .leading, spacing: Theme.s2) {
                HStack {
                    Text("EXAMPLE")
                        .font(Theme.caption.bold())
                        .tracking(1)
                        .foregroundStyle(Theme.textTertiary)
                    Spacer()
                    Image(systemName: "play.circle.fill")
                        .foregroundStyle(Theme.accent)
                }
                Text(segment.text)
                    .font(Theme.hanzi(20))
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.leading)
                if let p = segment.pinyin {
                    Text(p).font(Theme.caption).foregroundStyle(Theme.textSecondary)
                }
                Text(segment.english)
                    .font(Theme.body)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.s4)
            .cardStyle()
        }
        .buttonStyle(PressableStyle())
    }

    private var addButton: some View {
        Button {
            guard !inDeck else { return }
            let firstTime = !deck.hasEverAdded(word.hanzi)
            if deck.add(word: word, segment: segment, clip: clip) {
                if let segment {
                    discover.saveSentence(MinedSentence(text: segment.text, pinyin: segment.pinyin,
                                                        english: segment.english, clipID: clip?.id,
                                                        clipTitle: clip?.title, start: segment.start,
                                                        end: segment.end),
                                          forWord: word.hanzi)
                }
                if firstTime {
                    progress.award(.wordAdded)
                    incentives.record(.wordAdded(hanzi: word.hanzi))
                }
                SoundHaptics.shared.play(.wordAdded)
                withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) { justAdded = true }
            }
        } label: {
            HStack(spacing: Theme.s2) {
                Image(systemName: inDeck ? "checkmark.circle.fill" : "plus.circle.fill")
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: justAdded)
                Text(inDeck ? (justAdded ? "Added!" : "In your flashcards") : "Add to flashcards")
                    .contentTransition(.numericText())
            }
            .font(Theme.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Theme.s2)
        }
        .buttonStyle(PrimaryButtonStyle())
        .opacity(inDeck && !justAdded ? 0.6 : 1)
        .disabled(inDeck && !justAdded)
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: inDeck)
        .padding(.top, Theme.s2)
    }

    private var strokeOrderButton: some View {
        Button {
            showStrokes = true
        } label: {
            HStack(spacing: Theme.s2) {
                Image(systemName: "paintbrush.pointed.fill")
                Text("Stroke order")
            }
        }
        .buttonStyle(SecondaryButtonStyle())
        .accessibilityHint("Shows how to write \(word.hanzi)")
    }
}
