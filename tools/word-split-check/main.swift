// Checks the meanings of common words, and compares the app's word splitting with the words stored for the bundled clips.
//   tools/word-split-check/run.sh
// Prints every phrase with a bad cut, and exits non-zero if one of the fixed phrases splits wrongly.
import Foundation

let resources = URL(filePath: CommandLine.arguments[1])
let dictionary = try ChineseDictionary(url: resources.appending(path: "cedict.sqlite"))
let manifest = try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: resources.appending(path: "manifest.json")))

/// Where each token starts and ends, counting hanzi only: segment() trims spaces, so other characters can't be lined up.
func ranges(_ tokens: [String]) -> [Range<Int>] {
    var at = 0
    return tokens.compactMap { t in
        let n = t.filter(\.isHan).count
        defer { at += n }
        return n > 0 ? at..<at + n : nil
    }
}

func cross(_ a: Range<Int>, _ b: Range<Int>) -> Bool {
    a.overlaps(b) && !(a.lowerBound <= b.lowerBound && a.upperBound >= b.upperBound)
        && !(b.lowerBound <= a.lowerBound && b.upperBound >= a.upperBound)
}

let clips = manifest.clips
let phrases = clips.flatMap { c in c.segments.map { $0.words.map(\.hanzi) } }
let clock = ContinuousClock()
var failed = false
var bad = 0, worst = Duration.zero, total = Duration.zero
for stored in phrases {
    let text = stored.joined()
    var split: [String] = []
    let took = clock.measure { split = dictionary.segment(text) }
    total += took; worst = max(worst, took)
    if split.joined().filter(\.isHan) != text.filter(\.isHan) { failed = true; print("FAIL: hanzi lost or added in \(text)") }
    let words = ranges(stored)
    if ranges(split).contains(where: { t in words.contains { cross(t, $0) } }) {
        bad += 1
        print("BAD \(split.joined(separator: "/"))   stored: \(stored.joined(separator: "/"))")
    }
}
let again = clock.measure { for stored in phrases { _ = dictionary.segment(stored.joined()) } }
func ms(_ d: Duration) -> String { String(format: "%.2f ms", d / .milliseconds(1)) }
print("\(clips.count) clips, \(phrases.count) phrases, \(bad) with a bad cut")
print("time per phrase: \(ms(total / phrases.count)) first pass, \(ms(again / phrases.count)) second pass, \(ms(worst)) slowest")

func expect(_ text: String, _ want: [String]) {
    let got = dictionary.segment(text)
    if got != want { failed = true; print("FAIL: \(text) gave \(got), expected \(want)") }
}
expect("有机会", ["有", "机会"])
expect("你好", ["你好"])
expect("我想睡觉", ["我", "想", "睡觉"])
expect("看中国电影", ["看", "中国", "电影"])
expect("你好, OK 吗？我想睡觉!", ["你好", ", OK", "吗", "？", "我", "想", "睡觉", "!"])
expect("", [])
expect("你好㐂你好", ["你好", "㐂", "你好"])
if dictionary.best("㐂") != nil { failed = true; print("FAIL: 㐂 is in the dictionary, pick another missing character") }
expect("我们都会用", ["我们", "都", "会", "用"])

/// The first meaning and the reading shown under each word.
func expect(_ text: String, meanings want: [String]) {
    let got = dictionary.best(inLine: dictionary.segment(text)).map { "\($0?.pinyin ?? "-") \($0?.gloss.components(separatedBy: "; ").first ?? "-")" }
    if got != want { failed = true; print("FAIL: \(text) gave \(got), expected \(want)") }
}
expect("没", meanings: ["méi not"])
expect("我只喝水", meanings: ["wǒ I", "zhǐ only", "hē to drink", "shuǐ water"])
expect("三只猫", meanings: ["sān three", "zhī (measure word for animals)", "māo cat"])
expect("八点", meanings: ["bā eight", "diǎn o'clock"])
for (word, usual) in Array(EverydayMeanings.usual) + Array(EverydayMeanings.counted) + Array(EverydayMeanings.onTheClock)
where !dictionary.lookup(word).contains(where: { $0.pinyinNumbered == usual.reading }) {
    failed = true; print("FAIL: \(word) has no entry read \(usual.reading)")
}
if dictionary.best("年")?.traditional != "年" { failed = true; print("FAIL: 年 is not the entry for year") }
print("composed: 打篮球 = \(dictionary.bestOrComposed("打篮球").map { "\($0.pinyin) · \($0.gloss)" } ?? "nil")")
exit(failed ? 1 : 0)
