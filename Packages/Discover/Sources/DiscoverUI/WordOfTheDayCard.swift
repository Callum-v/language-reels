#if canImport(SwiftUI)
import SwiftUI
import DiscoverCore

/// Hero card: today's word, big, with a live stroke-order animation of its first character.
public struct WordOfTheDayCard: View {
    public let word: HSKWord
    public var isInDeck: Bool
    public var actions: DiscoverActions
    public var strokes: StrokeLibrary

    @State private var added = false
    @State private var appeared = false
    @State private var showStrokes = false

    public init(word: HSKWord, isInDeck: Bool, actions: DiscoverActions, strokes: StrokeLibrary = .shared) {
        self.word = word; self.isInDeck = isInDeck; self.actions = actions; self.strokes = strokes
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("Word of the day", systemImage: "sparkles")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
                Spacer()
                Pill(text: "HSK \(word.level)", color: .white)
            }

            HStack(alignment: .center, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(word.pinyin)
                        .font(.title3.weight(.medium))
                        .foregroundStyle(.white.opacity(0.9))
                    Text(word.hanzi)
                        .font(.system(size: word.hanzi.count > 2 ? 54 : 72, weight: .bold, design: .serif))
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    Text(word.english)
                        .font(.body)
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
                if let first = strokes.strokes(forWord: word.hanzi).first {
                    StrokeOrderView(strokes: first, showsControls: false, inkColor: .white, highlightColor: .white.opacity(0.75))
                        .frame(width: 104, height: 104)
                        .onTapGesture { showStrokes = true }
                }
            }

            HStack(spacing: 10) {
                Button { actions.speak(word.hanzi); Haptics.tap() } label: {
                    Label("Listen", systemImage: "speaker.wave.2.fill")
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(.white.opacity(0.16), in: Capsule())
                }
                Button {
                    guard !(isInDeck || added) else { return }
                    if actions.addWord(word) {
                        withAnimation(DiscoverTheme.spring) { added = true }
                        Haptics.success()
                    }
                } label: {
                    Label(isInDeck || added ? "In your deck" : "Add to deck",
                          systemImage: isInDeck || added ? "checkmark.circle.fill" : "plus.circle.fill")
                        .contentTransition(.symbolEffect(.replace))
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(.white, in: Capsule())
                        .foregroundStyle(DiscoverTheme.accent)
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .buttonStyle(PressableStyle())
        }
        .padding(22)
        .background {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(DiscoverTheme.heroGradient)
                .overlay {
                    // Decorative watermark glyph. Laid out in a frame that exactly matches the card,
                    // clipped to it, so it can never render outside the card (it used to leak above it).
                    Text(String(word.hanzi.prefix(1)))
                        .font(.system(size: 180, weight: .black, design: .serif))
                        .foregroundStyle(.white.opacity(0.07))
                        .lineLimit(1)
                        .fixedSize()
                        .offset(x: 24, y: -12)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .clipped()
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                .compositingGroup()
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .compositingGroup()
        .shadow(color: DiscoverTheme.accent.opacity(0.45), radius: 24, y: 12)
        .scaleEffect(appeared ? 1 : 0.96)
        .opacity(appeared ? 1 : 0)
        .onAppear { withAnimation(DiscoverTheme.spring.delay(0.05)) { appeared = true } }
        .sheet(isPresented: $showStrokes) { CharacterStudySheet(word: word.hanzi, pinyin: word.pinyin, english: word.english, speak: actions.speak) }
    }
}

/// Full-screen stroke practice for a word (also usable from the app's word detail sheet).
public struct CharacterStudySheet: View {
    public let word: String
    public var pinyin: String?
    public var english: String?
    public var speak: @MainActor (String) -> Void

    @Environment(\.dismiss) private var dismiss

    public init(word: String, pinyin: String? = nil, english: String? = nil, speak: @escaping @MainActor (String) -> Void = { _ in }) {
        self.word = word; self.pinyin = pinyin; self.english = english; self.speak = speak
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 4) {
                        if let pinyin { Text(pinyin).font(.title3).foregroundStyle(.secondary) }
                        Text(word).font(.system(size: 44, weight: .bold, design: .serif))
                        if let english { Text(english).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center) }
                    }
                    WordStrokesView(word: word).padding(.horizontal)
                    Text("Tap the grid to replay. Step through with the arrows.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .padding(.vertical)
            }
            .background(DiscoverTheme.background)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button { speak(word) } label: { Image(systemName: "speaker.wave.2.fill") }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
#endif
