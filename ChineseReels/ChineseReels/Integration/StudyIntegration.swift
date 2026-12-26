import Foundation
import StudyCore
import IncentivesCore
import IncentivesUI

/// Bridges the Study package's "add to flashcards" into the app's DeckStore
/// (keeps the bundled example sentence) and reports new words to incentives.
@MainActor
final class StudyDeckSink: StudyFlashcardSink {
    private let deck: DeckStore
    private let incentives: IncentivesStore
    private let progress: ProgressStore

    init(deck: DeckStore, incentives: IncentivesStore, progress: ProgressStore) {
        self.deck = deck
        self.incentives = incentives
        self.progress = progress
    }

    nonisolated func addToFlashcards(_ w: StudyCore.Word) -> Bool {
        MainActor.assumeIsolated { add(w) }
    }

    nonisolated func isInFlashcards(_ hanzi: String) -> Bool {
        MainActor.assumeIsolated { deck.contains(hanzi) }
    }

    private func add(_ w: StudyCore.Word) -> Bool {
        let appWord = Word(hanzi: w.hanzi, pinyin: w.pinyin, english: w.english,
                           start: nil, end: nil, hsk: w.hsk, punct: nil)
        let segment = w.example.map {
            Segment(start: 0, end: 0, text: $0.hanzi, pinyin: $0.pinyin, english: $0.english, words: [])
        }
        let isNewEver = !deck.hasEverAdded(w.hanzi)
        let added = deck.add(word: appWord, segment: segment, clip: nil)
        // Batch "add all 10" goes through addBatch -> addToFlashcards, so each word lands here.
        if added && isNewEver {
            progress.award(.wordAdded)
            incentives.record(.wordAdded(hanzi: w.hanzi))
        }
        return added
    }
}

enum StudyIntegration {
    /// Bundled data is validated by the package tests.
    static let library: StudyLibrary = try! StudyLibrary.bundled()
}

import SwiftUI
import StudyUI

/// The Study tab: builds one StudyStore wired to the deck + incentives.
struct StudyTabView: View {
    @Environment(DeckStore.self) private var deck
    @Environment(IncentivesStore.self) private var incentives
    @Environment(ProgressStore.self) private var progress
    @State private var store: StudyStore?

    var body: some View {
        Group {
            if let store {
                StudyHomeView(store: store, extra: AnyView(StudyStartHereSection()))
            } else {
                Color.clear
            }
        }
        .onAppear {
            if store == nil {
                store = StudyStore(library: StudyIntegration.library,
                                   sink: StudyDeckSink(deck: deck, incentives: incentives,
                                                      progress: progress))
            }
        }
    }
}
