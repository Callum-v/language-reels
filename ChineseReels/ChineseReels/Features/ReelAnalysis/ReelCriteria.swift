import Foundation

/// How much Chinese the learner knows, in the order onboarding asks it.
enum ReelLevel: Int, CaseIterable {
    case beginner, fewWords, pinyin, chatting

    /// Set by onboarding and in Settings.
    static let key = "learnerLevel"
    static var saved: ReelLevel { ReelLevel(rawValue: UserDefaults.standard.integer(forKey: key)) ?? .beginner }

    /// The learner's own answer, or higher once their flashcards show it.
    static func current(knownHSK: Int) -> ReelLevel { max(saved, ReelLevel(rawValue: min(knownHSK, 3)) ?? .beginner) }
    private static func max(_ a: ReelLevel, _ b: ReelLevel) -> ReelLevel { a.rawValue > b.rawValue ? a : b }

    /// Syllables a second (`SpeechPace`): the best speed for this level, and the most it allows.
    /// Searches for learners' Chinese return about 3 to 4.5, half of it under 3.7.
    var ideal: Double { [3.0, 3.3, 3.6, 4.2][rawValue] }
    var fastest: Double { [3.6, 3.8, 4.1, 5.0][rawValue] }
}

/// What a reel must pass before it is shown. Change the numbers here to change the feed.
/// No app types in here, so tools/reel-check can run it on the Mac.
enum ReelCriteria {
    /// Long enough to hear a sentence, short enough to replay.
    static let seconds = 5.0...90.0
    /// Characters of Chinese that must be heard.
    static let minChinese = 6
    /// English letters for each Chinese character: a name like LINE passes, an explanation in English doesn't.
    /// On 40 real reels the Chinese ones had 0.18 or less, the mixed ones 0.35 or more.
    static let maxEnglish = 0.2
    /// How sure Apple is of its characters, on average. Below this it was another language or a play on sounds.
    static let minSure = 0.8
    /// Share of the talking that gave no Chinese: 0.18 or less in those reels, 0.5 or more in a half-Turkish one.
    static let maxMissed = 0.25
    /// Reels from one creator in each batch.
    static let perCreator = 2
    /// Characters only Cantonese uses. The app teaches Mandarin.
    private static let cantonese = Set("嘅咗喺嚟啲嗰佢哋冇咁")

    struct Find {
        var code: String
        var user: String
        var text: String
        /// Nil when unknown.
        var seconds: Double?
    }

    /// From the post's details alone, before anything is downloaded: Chinese in the post text, right length.
    static func worthHearing(_ reel: Find) -> Bool {
        isMandarin(reel.text) && reel.seconds.map(seconds.contains) != false
    }

    /// After listening: reels too fast for the learner are out, the best speed for them comes first, those without speech last.
    static func pick(_ reels: [(reel: Find, pace: Double?)], for level: ReelLevel) -> [String] {
        var from: [String: Int] = [:]
        let off = { (pace: Double?) in pace.map { abs($0 - level.ideal) } ?? .infinity }
        return reels.filter { ($0.pace ?? 0) <= level.fastest }
            .sorted { off($0.pace) < off($1.pace) }
            .filter { from[$0.reel.user, default: 0] += 1; return from[$0.reel.user]! <= perCreator }
            .map(\.reel.code)
    }

    /// The check on the speech itself: enough Mandarin, clearly heard, and next to nothing else.
    /// `syllables` is when anyone speaks: stretches the Mandarin model wrote nothing for are another language, or noise.
    static func isAllChinese(_ heard: [CaptionExtractor.Piece], syllables: [Double]) -> Bool {
        let text = heard.map(\.text).joined()
        let chinese = text.filter(CaptionExtractor.isHan).count
        guard isMandarin(text), chinese >= minChinese else { return false }
        let english = text.filter { $0.isASCII && $0.isLetter }.count
        let sure = heard.reduce(0) { $0 + $1.confidence } / Double(heard.count)
        let missed = syllables.filter { at in !heard.contains { $0.start - 1 < at && at < $0.end + 1 } }.count
        return Double(english) <= Double(chinese) * maxEnglish && sure >= minSure && Double(missed) <= Double(syllables.count) * maxMissed
    }

    /// Chinese characters, with no Japanese kana, Korean or Cantonese among them.
    static func isMandarin(_ text: String) -> Bool {
        text.contains(where: CaptionExtractor.isHan) && !text.contains(where: cantonese.contains)
            && !text.unicodeScalars.contains { (0x3041...0x3096).contains($0.value) || (0x30A1...0x30FA).contains($0.value) || (0xAC00...0xD7A3).contains($0.value) }
    }
}
