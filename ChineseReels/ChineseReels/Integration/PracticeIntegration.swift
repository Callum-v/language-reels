// Practice package (Packages/Practice) integration.
// Compiled only once the PracticeUI + PracticeCore products are linked to the ChineseReels target.
#if canImport(PracticeUI) && canImport(PracticeCore)
import SwiftUI
import PracticeCore
import PracticeUI
import IncentivesCore
import IncentivesUI

// MARK: - Model mappings

extension Card {
    var practiceItem: PracticeItem {
        PracticeItem(hanzi: hanzi, pinyin: pinyin, english: english,
                     sentence: exampleZh, sentenceEnglish: exampleEn,
                     hsk: ChineseDictionary.shared?.best(hanzi)?.hsk)
    }
}

extension Clip {
    /// Non-punctuation words with pinyin and a meaning, each with its segment as the sentence.
    var practiceRecentClip: RecentClip {
        let words = segments.flatMap { seg in
            seg.words.compactMap { w -> ClipWord? in
                guard !w.isPunctuation, let py = w.pinyin, !py.isEmpty else { return nil }
                let en = w.english ?? ChineseDictionary.shared?.best(w.hanzi)?.gloss ?? ""
                guard !en.isEmpty else { return nil }
                return ClipWord(hanzi: w.hanzi, pinyin: py, english: en,
                                sentence: seg.text, sentenceEnglish: seg.english, hsk: w.hsk)
            }
        }
        return RecentClip(title: titleZh ?? title, words: words)
    }
}

// MARK: - Audio

/// Routes practice audio through the app's Speaker (same voice as the reels).
@MainActor
final class AppPracticeSpeaker: PracticeSpeaking {
    static let shared = AppPracticeSpeaker()
    private init() {}
    func speak(_ text: String, slow: Bool) { Speaker.shared.speak(text, rate: slow ? 0.28 : 0.42) }
    /// Speaker has no stop(); the next speak() interrupts the current utterance anyway.
    func stop() {}
}

// MARK: - Deck + XP bridge

@MainActor
enum PracticeIntegration {
    /// Adds a practice word to the flashcard deck (keeps its example sentence) and reports it.
    @discardableResult
    static func addToDeck(_ item: PracticeItem, deck: DeckStore,
                          incentives: IncentivesStore, progress: ProgressStore) -> Bool {
        let word = Word(hanzi: item.hanzi, pinyin: item.pinyin, english: item.english,
                        start: nil, end: nil, hsk: item.hsk, punct: nil)
        let segment = item.sentence.map {
            Segment(start: 0, end: 0, text: $0, pinyin: nil, english: item.sentenceEnglish ?? "", words: [])
        }
        let isNewEver = !deck.hasEverAdded(item.hanzi)
        let added = deck.add(word: word, segment: segment, clip: nil)
        if added && isNewEver {
            progress.award(.wordAdded)
            incentives.record(.wordAdded(hanzi: item.hanzi))
        }
        return added
    }

    /// Session finished. IncentivesCore has no practice event or raw-XP call yet, so XP is not
    /// credited. When `IncentiveEvent.practiceFinished(mode:xp:)` exists, record it here:
    ///     incentives.record(.practiceFinished(mode: result.mode.rawValue, xp: result.xp))
    static func finished(_ result: PracticeResult, incentives: IncentivesStore) {
        _ = result
        _ = incentives
    }
}

// MARK: - Views

/// Practice hub (tone trainer, listening, pinyin typing, clip quiz).
/// Pushed from the Study tab's NavigationStack, so it has no NavigationStack of its own.
struct PracticeEntryView: View {
    @Environment(DeckStore.self) private var deck
    @Environment(ClipLibrary.self) private var library
    @Environment(IncentivesStore.self) private var incentives
    @Environment(ProgressStore.self) private var progress
    /// Set by the feed when a reel finishes (not wired yet; empty = no clip quiz offered).
    @AppStorage("lastClipID") private var lastClipID = ""

    var body: some View {
        PracticeHubView(
            items: deck.cards.map(\.practiceItem),
            recentClip: recentClip,
            speaker: AppPracticeSpeaker.shared,
            onAddToDeck: { item in
                PracticeIntegration.addToDeck(item, deck: deck, incentives: incentives, progress: progress)
            },
            onFinish: { result in
                PracticeIntegration.finished(result, incentives: incentives)
            }
        )
    }

    private var recentClip: RecentClip? {
        guard !lastClipID.isEmpty, let clip = library.clip(id: lastClipID) else { return nil }
        let rc = clip.practiceRecentClip
        return rc.words.isEmpty ? nil : rc
    }
}

/// Row for the Study tab's "Start here" block (flat style, matches the other LessonRows there).
/// Must sit inside a NavigationStack.
struct PracticeLinkRow: View {
    var body: some View {
        NavigationLink { PracticeEntryView() } label: {
            LessonRow(symbol: "dumbbell.fill", title: "Tone & listening practice",
                      subtitle: "Tone trainer, listening, pinyin typing, clip quiz", card: false)
        }
    }
}
#endif
