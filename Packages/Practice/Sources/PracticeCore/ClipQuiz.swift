import Foundation

/// A word as it appeared in a reel, with the sentence around it.
public struct ClipWord: Hashable, Codable, Sendable {
    public var hanzi: String
    public var pinyin: String
    public var english: String
    /// Full sentence (segment text) the word was in.
    public var sentence: String
    public var sentenceEnglish: String
    public var hsk: Int?

    public init(hanzi: String, pinyin: String, english: String, sentence: String, sentenceEnglish: String, hsk: Int? = nil) {
        self.hanzi = hanzi
        self.pinyin = pinyin
        self.english = english
        self.sentence = sentence
        self.sentenceEnglish = sentenceEnglish
        self.hsk = hsk
    }

    public var item: PracticeItem {
        PracticeItem(hanzi: hanzi, pinyin: pinyin, english: english, sentence: sentence, sentenceEnglish: sentenceEnglish, hsk: hsk)
    }
}

/// Post-reel quiz: a short mixed set (meaning, listening, cloze, tone) over words from one clip.
public struct ClipQuiz: Sendable {
    public let clipTitle: String
    public let words: [ClipWord]
    private let padding: [PracticeItem]

    /// `words`: the clip's non-punctuation words, in order. Duplicates are merged.
    public init(clipTitle: String, words: [ClipWord], padding: [PracticeItem] = StarterWords.items) {
        self.clipTitle = clipTitle
        var seen = Set<String>()
        self.words = words.filter { !$0.hanzi.isEmpty && !$0.pinyin.isEmpty && seen.insert($0.hanzi).inserted }
        self.padding = padding
    }

    public var isPlayable: Bool { words.count >= PracticeMode.clipQuiz.minimumItems }

    /// Up to `count` questions. Prefers harder (higher HSK / longer) words, cycles question kinds.
    public func questions(count: Int = 6, seed: UInt64 = UInt64.random(in: 0...UInt64.max)) -> [Question] {
        var rng = SeededRNG(seed: seed)
        let ranked = words.sorted {
            ($0.hsk ?? 3, $0.hanzi.count) > ($1.hsk ?? 3, $1.hanzi.count)
        }
        let targets = Distractors.shuffled(Array(ranked.prefix(max(count, 1))), rng: &rng)
        let pool = words.map(\.item) + padding
        let kinds: [Question.Kind] = [.meaning, .cloze, .listening, .tone]
        var out: [Question] = []
        for (i, w) in targets.enumerated() {
            var kind = kinds[i % kinds.count]
            // Cloze needs the word to be a strict part of its sentence.
            if kind == .cloze && !(w.sentence.contains(w.hanzi) && w.sentence.count > w.hanzi.count) { kind = .meaning }
            // Tone question uses single-syllable words only.
            if kind == .tone && w.item.syllables.count != 1 { kind = .listening }
            out.append(makeQuestion(kind, w, index: i, pool: pool, rng: &rng))
        }
        return out
    }

    private func makeQuestion(_ kind: Question.Kind, _ w: ClipWord, index i: Int, pool: [PracticeItem], rng: inout SeededRNG) -> Question {
        let item = w.item
        let reveal = "\(w.hanzi) · \(w.pinyin) · \(w.english)"
        switch kind {
        case .tone:
            let syl = item.syllables[0]
            let tones = syl.tone == .neutral ? Tone.allCases : Tone.full
            return Question(id: "clip-\(i)-tone", kind: .tone, prompt: w.hanzi, hint: "Which tone? “\(item.shortEnglish)”",
                            audio: w.hanzi,
                            choices: tones.map { Choice(id: String($0.rawValue), label: Pinyin.applyMark(syl.base, tone: $0), detail: $0.name) },
                            answer: String(syl.tone.rawValue), item: item, reveal: reveal)
        case .cloze:
            let blank = String(repeating: "＿", count: w.hanzi.count)
            let wrong = Distractors.pick(for: item, from: pool, count: 3, rng: &rng)
            let options = Distractors.shuffled([item] + wrong, rng: &rng)
            return Question(id: "clip-\(i)-cloze", kind: .cloze,
                            prompt: w.sentence.replacingOccurrences(of: w.hanzi, with: blank),
                            hint: w.sentenceEnglish, audio: w.sentence,
                            choices: options.map { Choice(id: $0.hanzi, label: $0.hanzi, detail: $0.pinyin) },
                            answer: w.hanzi, item: item, reveal: reveal)
        case .listening:
            let wrong = Distractors.pick(for: item, from: pool, count: 3, rng: &rng)
            let options = Distractors.shuffled([item] + wrong, rng: &rng)
            return Question(id: "clip-\(i)-listen", kind: .listening, prompt: "", audio: w.hanzi,
                            choices: options.map { Choice(id: $0.hanzi, label: $0.shortEnglish) },
                            answer: w.hanzi, item: item, reveal: reveal)
        default:
            let wrong = Distractors.pick(for: item, from: pool, count: 3, rng: &rng)
            let options = Distractors.shuffled([item] + wrong, rng: &rng)
            return Question(id: "clip-\(i)-meaning", kind: .meaning, prompt: w.hanzi, hint: w.pinyin, audio: w.hanzi,
                            choices: options.map { Choice(id: $0.hanzi, label: $0.shortEnglish) },
                            answer: w.hanzi, item: item, reveal: reveal)
        }
    }
}
