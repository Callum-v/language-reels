import Foundation

/// One example sentence attached to a word.
public struct WordExample: Codable, Hashable, Sendable {
    public var hanzi: String
    public var pinyin: String
    public var english: String

    public init(hanzi: String, pinyin: String, english: String) {
        self.hanzi = hanzi
        self.pinyin = pinyin
        self.english = english
    }
}

/// A frequency-ranked vocabulary word.
public struct Word: Codable, Hashable, Identifiable, Sendable {
    public var rank: Int
    public var hanzi: String
    public var pinyin: String
    public var english: String
    public var pos: String
    public var hsk: Int?
    public var example: WordExample?

    public var id: Int { rank }

    public init(rank: Int, hanzi: String, pinyin: String, english: String, pos: String, hsk: Int? = nil, example: WordExample? = nil) {
        self.rank = rank
        self.hanzi = hanzi
        self.pinyin = pinyin
        self.english = english
        self.pos = pos
        self.hsk = hsk
        self.example = example
    }
}

/// One coloured chunk of a grammar example sentence.
public struct SentencePart: Codable, Hashable, Sendable {
    public enum Role: String, Codable, CaseIterable, Hashable, Sendable {
        case subject, verb, object, time, place, measure, negation, particle
        case adjective, adverb, question, connector, other

        /// Unknown role strings decode as `.other` so new data never breaks old apps.
        public init(from decoder: Decoder) throws {
            let raw = try decoder.singleValueContainer().decode(String.self)
            self = Role(rawValue: raw) ?? .other
        }

        public var label: String { rawValue.capitalized }
    }

    public var text: String
    public var role: Role

    public init(text: String, role: Role) {
        self.text = text
        self.role = role
    }
}

public struct GrammarExample: Codable, Hashable, Sendable {
    public var parts: [SentencePart]
    public var pinyin: String
    public var english: String

    /// Full hanzi sentence (parts concatenated).
    public var hanzi: String { parts.map(\.text).joined() }

    public init(parts: [SentencePart], pinyin: String, english: String) {
        self.parts = parts
        self.pinyin = pinyin
        self.english = english
    }
}

public struct QuizQuestion: Codable, Hashable, Sendable {
    public var prompt: String
    public var choices: [String]
    public var answer: Int
    public var explanation: String

    public func isCorrect(_ choice: Int) -> Bool { choice == answer }

    public init(prompt: String, choices: [String], answer: Int, explanation: String) {
        self.prompt = prompt
        self.choices = choices
        self.answer = answer
        self.explanation = explanation
    }
}

public struct GrammarLesson: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var order: Int
    public var title: String
    public var summary: String
    public var rule: String
    public var pattern: String
    public var examples: [GrammarExample]
    public var quiz: [QuizQuestion]

    /// Rule split into paragraphs on blank lines.
    public var ruleParagraphs: [String] {
        rule.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    public init(id: String, order: Int, title: String, summary: String, rule: String, pattern: String, examples: [GrammarExample], quiz: [QuizQuestion]) {
        self.id = id
        self.order = order
        self.title = title
        self.summary = summary
        self.rule = rule
        self.pattern = pattern
        self.examples = examples
        self.quiz = quiz
    }
}

/// File wrappers matching the JSON top level.
struct WordsFile: Codable { var version: Int; var words: [Word] }
struct GrammarFile: Codable { var version: Int; var lessons: [GrammarLesson] }
