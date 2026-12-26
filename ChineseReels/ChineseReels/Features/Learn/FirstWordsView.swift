import SwiftUI
import IncentivesCore
import IncentivesUI

/// 50 high-value beginner words, looked up in the bundled dictionary and sorted by how common they are.
struct FirstWordsView: View {
    @Environment(DeckStore.self) private var deck
    @Environment(IncentivesStore.self) private var incentives
    @Environment(ProgressStore.self) private var progress

    private static let starter = """
    我 你 他 她 是 不 的 了 好 们 有 在 这 那 什么 吗 很 也 都 要 \
    去 来 吃 喝 看 说 想 谢谢 对不起 再见 请 水 茶 咖啡 米饭 钱 多少 \
    一 二 三 四 五 六 七 八 九 十 今天 明天 朋友 喜欢 爱 名字 中国
    """

    @State private var entries: [DictEntry] = []

    var body: some View {
        List {
            Section {
                ForEach(entries) { e in
                    row(e)
                        .listRowBackground(Theme.surface)
                }
            } footer: {
                Text("Tap a word to hear it. Tap + to add it to your flashcards.")
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .scrollContentBackground(.hidden)
        .screenBackground()
        .navigationTitle("First 50 words")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard entries.isEmpty, let dict = ChineseDictionary.shared else { return }
            let words = Self.starter.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\\" }).map(String.init)
            entries = words.compactMap { dict.best($0) }
                .sorted { ($0.frequencyRank ?? .max) < ($1.frequencyRank ?? .max) }
        }
    }

    private func row(_ e: DictEntry) -> some View {
        HStack(spacing: Theme.s3) {
            Button {
                Haptics.select()
                Speaker.shared.speak(e.simplified)
            } label: {
                HStack(spacing: Theme.s3) {
                    Text(e.simplified).font(Theme.hanzi(28)).foregroundStyle(Theme.textPrimary)
                        .frame(minWidth: 56, alignment: .leading)
                    VStack(alignment: .leading, spacing: 2) {
                        ToneText(pinyin: e.pinyin, size: 15)
                        Text(e.gloss).font(Theme.caption).foregroundStyle(Theme.textSecondary)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.plain)

            if deck.contains(e.simplified) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.gold)
            } else {
                Button { add(e) } label: {
                    Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Theme.accent)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func add(_ e: DictEntry) {
        let word = Word(hanzi: e.simplified, pinyin: e.pinyin, english: e.gloss, hsk: e.hsk)
        let firstTime = !deck.hasEverAdded(e.simplified)
        if deck.add(word: word, segment: nil, clip: nil) {
            Haptics.success()
            if firstTime {
                progress.award(.wordAdded)
                incentives.record(.wordAdded(hanzi: e.simplified))
            }
        }
    }
}
