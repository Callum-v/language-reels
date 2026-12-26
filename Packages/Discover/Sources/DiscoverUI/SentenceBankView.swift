#if canImport(SwiftUI)
import SwiftUI
import DiscoverCore

/// One saved sentence: hanzi with linked words highlighted, pinyin, English, source clip.
/// In cloze mode the linked words are blanked until tapped.
struct SentenceRow: View {
    let sentence: MinedSentence
    var cloze: Bool = false
    var actions: DiscoverActions
    @State private var revealed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            sentenceText
                .font(.system(.title3, design: .serif).weight(.semibold))
                .onTapGesture { withAnimation(DiscoverTheme.spring) { revealed.toggle() } }
            if !cloze || revealed {
                if let p = sentence.pinyin { Text(p).font(.subheadline).foregroundStyle(.secondary) }
                Text(sentence.english).font(.subheadline)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
            HStack(spacing: 8) {
                ForEach(sentence.words, id: \.self) { Pill(text: $0, color: DiscoverTheme.jade) }
                Spacer()
                if sentence.favorite { Image(systemName: "star.fill").foregroundStyle(DiscoverTheme.accent2) }
                Button { actions.speak(sentence.text) } label: { Image(systemName: "speaker.wave.2.fill") }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
                if let clip = sentence.clipID {
                    Button { actions.playClip(clip) } label: {
                        Label(sentence.clipTitle ?? "Reel", systemImage: "play.rectangle.fill").labelStyle(.iconOnly)
                    }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
                }
            }
            .font(.footnote)
        }
        .glassCard(padding: 16)
    }

    private var sentenceText: Text {
        sentence.runs(highlighting: sentence.words).reduce(Text("")) { acc, run in
            if run.isHighlighted {
                let shown = cloze && !revealed ? String(repeating: "＿", count: run.text.count) : run.text
                return acc + Text(shown).foregroundColor(DiscoverTheme.accent2)
            }
            return acc + Text(run.text)
        }
    }
}

/// The full sentence bank: search, cloze practice toggle, favourite and delete.
public struct SentenceBankView: View {
    @Bindable var store: DiscoverStore
    var actions: DiscoverActions
    @State private var query = ""
    @State private var cloze = false
    @State private var favoritesOnly = false

    public init(store: DiscoverStore, actions: DiscoverActions) {
        self.store = store; self.actions = actions
    }

    private var results: [MinedSentence] {
        store.bank.search(query).filter { !favoritesOnly || $0.favorite }
    }

    public var body: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                Picker("Mode", selection: $cloze) {
                    Text("Read").tag(false)
                    Text("Cloze").tag(true)
                }
                .pickerStyle(.segmented)

                if results.isEmpty {
                    ContentUnavailableView(
                        store.bank.isEmpty ? "No sentences yet" : "No matches",
                        systemImage: "text.quote",
                        description: Text(store.bank.isEmpty
                            ? "Add a word from any reel and its whole sentence lands here as context."
                            : "Try pinyin without tones, English, or hanzi.")
                    )
                    .padding(.top, 40)
                }
                ForEach(results) { s in
                    SentenceRow(sentence: s, cloze: cloze, actions: actions)
                        .contextMenu {
                            Button { store.toggleFavorite(id: s.id) } label: {
                                Label(s.favorite ? "Unfavourite" : "Favourite", systemImage: "star")
                            }
                            Button(role: .destructive) { withAnimation { store.removeSentence(id: s.id) } } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                        .transition(.asymmetric(insertion: .scale(scale: 0.95).combined(with: .opacity), removal: .opacity))
                }
            }
            .padding()
            .animation(DiscoverTheme.spring, value: results.map(\.id))
        }
        .background(DiscoverTheme.background)
        .navigationTitle("Sentence bank")
        .searchable(text: $query, prompt: "Hanzi, pinyin or English")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { favoritesOnly.toggle() } label: {
                    Image(systemName: favoritesOnly ? "star.fill" : "star")
                }
            }
        }
    }
}
#endif
