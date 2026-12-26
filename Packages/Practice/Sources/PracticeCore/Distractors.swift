import Foundation

enum Distractors {
    /// Pick `count` other items to use as wrong answers. Prefers items with a similar
    /// number of characters and a different meaning, so the quiz is not trivially easy.
    static func pick(for target: PracticeItem, from pool: [PracticeItem], count: Int, rng: inout SeededRNG) -> [PracticeItem] {
        var seenMeaning: Set<String> = [target.shortEnglish.lowercased()]
        var seenHanzi: Set<String> = [target.hanzi]
        let candidates = pool.filter { $0.hanzi != target.hanzi }
            .map { item -> (PracticeItem, UInt64) in
                let lenGap = abs(item.hanzi.count - target.hanzi.count)
                // Lower sort key = better. Random tiebreak.
                return (item, UInt64(lenGap) << 32 | (rng.next() & 0xFFFF_FFFF))
            }
            .sorted { $0.1 < $1.1 }
            .map(\.0)
        var out: [PracticeItem] = []
        for c in candidates where out.count < count {
            let m = c.shortEnglish.lowercased()
            guard !seenMeaning.contains(m), !seenHanzi.contains(c.hanzi) else { continue }
            seenMeaning.insert(m); seenHanzi.insert(c.hanzi)
            out.append(c)
        }
        return out
    }

    static func shuffled<T>(_ a: [T], rng: inout SeededRNG) -> [T] {
        var a = a
        a.shuffle(using: &rng)
        return a
    }
}

/// Common beginner words used to pad distractors when the user's deck is small.
public enum StarterWords {
    public static let items: [PracticeItem] = [
        .init(hanzi: "你好", pinyin: "nǐ hǎo", english: "hello"),
        .init(hanzi: "谢谢", pinyin: "xiè xie", english: "thank you"),
        .init(hanzi: "朋友", pinyin: "péng you", english: "friend"),
        .init(hanzi: "喜欢", pinyin: "xǐ huan", english: "to like"),
        .init(hanzi: "吃", pinyin: "chī", english: "to eat"),
        .init(hanzi: "喝", pinyin: "hē", english: "to drink"),
        .init(hanzi: "水", pinyin: "shuǐ", english: "water"),
        .init(hanzi: "猫", pinyin: "māo", english: "cat"),
        .init(hanzi: "狗", pinyin: "gǒu", english: "dog"),
        .init(hanzi: "大", pinyin: "dà", english: "big"),
        .init(hanzi: "小", pinyin: "xiǎo", english: "small"),
        .init(hanzi: "今天", pinyin: "jīn tiān", english: "today"),
        .init(hanzi: "明天", pinyin: "míng tiān", english: "tomorrow"),
        .init(hanzi: "老师", pinyin: "lǎo shī", english: "teacher"),
        .init(hanzi: "学生", pinyin: "xué sheng", english: "student"),
        .init(hanzi: "咖啡", pinyin: "kā fēi", english: "coffee"),
        .init(hanzi: "飞机", pinyin: "fēi jī", english: "airplane"),
        .init(hanzi: "工作", pinyin: "gōng zuò", english: "to work"),
        .init(hanzi: "漂亮", pinyin: "piào liang", english: "pretty"),
        .init(hanzi: "中国", pinyin: "Zhōng guó", english: "China"),
    ]
}
