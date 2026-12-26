// Runs the app's speech captions and reel rules on the Mac.
//   swiftc -O -o /tmp/igcheck tools/reel-check/main.swift ChineseReels/ChineseReels/Features/ReelAnalysis/{CaptionExtractor,SpeechPace,ReelCriteria,TextFinder,TextCover}.swift
//   /tmp/igcheck                 self-check
//   /tmp/igcheck video.mp4 ...   print what it hears in each video, whether the reel is all Chinese, and how its text is hidden
import CoreGraphics
import Foundation

func check(_ ok: Bool, _ what: String) { if !ok { print("FAIL: \(what)"); exit(1) } }
typealias P = CaptionExtractor.Piece
/// One piece for each character, 0.2 s each. A dot makes the next one 1 s: how Apple marks a pause.
func say(_ text: String, sure: Double = 1) -> [P] {
    var out: [P] = [], at = 0.0, long = false
    for c in text {
        if c == "." { long = true; continue }
        out.append(P(text: String(c), start: at, end: at + (long ? 1 : 0.2), confidence: sure))
        at = out.last!.end; long = false
    }
    return out
}

let split = CaptionExtractor.lines(from: say("你好，我是学生。.你叫什么名字？"))
check(split.map(\.text) == ["你好，", "我是学生。", "你叫什么名字？"], "speech splits at punctuation: \(split)")
check(abs(split[2].start - (say("你好，我是学生。").last!.end + 0.8)) < 0.01, "a line starts when it is said, after the pause: \(split)")
check(CaptionExtractor.lines(from: say("我想喝水.我想喝咖啡")).map(\.text) == ["我想喝水", "我想喝咖啡"], "speech splits at a pause")
let word = CaptionExtractor.lines(from: say("我很喜欢咖.啡")).map(\.text)
check(word == ["我很喜欢咖啡"], "never inside a word: \(word)")
check(CaptionExtractor.lines(from: say("我今天早上八点起床然后去学校学习中文下午回家做作业")).allSatisfy { $0.text.count <= 22 }, "long speech is split")
check(CaptionExtractor.lines(from: []).isEmpty, "silence")

let talk = Array(stride(from: 0.1, to: 3, by: 0.2))
check(ReelCriteria.isAllChinese(say("你今天怎么样我很好谢谢你呢"), syllables: talk), "all Chinese")
check(ReelCriteria.isAllChinese(say("加我LINE之后传个信息给我好不好啊我的朋友们谢谢你"), syllables: talk), "a name in English is fine")
check(!ReelCriteria.isAllChinese(say("How do you say 我不知道 in Chinese"), syllables: talk), "explained in English")
check(!ReelCriteria.isAllChinese(say("你今天怎么样我很好谢谢你呢", sure: 0.6), syllables: talk), "badly heard")
check(!ReelCriteria.isAllChinese(say("你今天怎么样我很好谢谢你呢"), syllables: talk + stride(from: 10, to: 20, by: 0.2)), "then ten seconds of another language")
check(!ReelCriteria.isAllChinese(say("你好"), syllables: [0.1, 0.3]) && !ReelCriteria.isAllChinese([], syllables: talk), "too little Chinese")
check(!ReelCriteria.isAllChinese(say("我哋今天去边度食饭呀好唔好"), syllables: talk), "Cantonese")
func find(_ code: String, _ text: String = "慢速中文", user: String = "a", seconds: Double? = 30) -> ReelCriteria.Find {
    .init(code: code, user: user, text: text, seconds: seconds)
}
check(ReelCriteria.worthHearing(find("a")) && ReelCriteria.worthHearing(find("a", seconds: nil)), "Chinese post text of a normal or unknown length")
check(!ReelCriteria.worthHearing(find("a", "Learn Chinese")), "no Chinese in the post text")
check(!ReelCriteria.worthHearing(find("a", "中国語の勉強")) && !ReelCriteria.worthHearing(find("a", "中文 한국어")), "Japanese and Korean posts")
check(!ReelCriteria.worthHearing(find("a", "你喺邊度")), "Cantonese posts")
check(!ReelCriteria.worthHearing(find("a", seconds: 3)) && !ReelCriteria.worthHearing(find("a", seconds: 200)), "too short and too long")
let voices: [(ReelCriteria.Find, Double?)] = [(find("mid"), 3.5), (find("silent", user: "b"), nil), (find("fast", user: "c"), 4.8), (find("slow"), 2.3), (find("third"), 2.9)]
check(ReelCriteria.pick(voices, for: .beginner) == ["third", "mid", "silent"], "best speed for a beginner first, silent last, fast ones out, two per creator")
check(ReelCriteria.pick(voices, for: .chatting).first == "fast", "someone who can chat gets faster speech")
check(TextFinder.moments(in: 8) == [0.5, 1.5, 2.5, 3.5, 4.5, 5.5, 6.5, 7.5], "a short reel is looked at eight times")
check(TextFinder.moments(in: 30).count == 10 && TextFinder.moments(in: 90).count == 12 && TextFinder.moments(in: 90).last! < 90, "a longer one ten to twelve times, never past its end")
let subtitle = TextFinder.fromTop(CGRect(x: 0.25, y: 0.125, width: 0.5, height: 0.125))
check(subtitle == CGRect(x: 0.25, y: 0.75, width: 0.5, height: 0.125), "a subtitle at the bottom is counted from the top: \(subtitle)")
print("self-check passed")

for path in CommandLine.arguments.dropFirst() {
    let url = URL(fileURLWithPath: path), t = Date()
    let samples = try await SpeechPace.samples(of: url, seconds: 100)
    let heard = try await CaptionExtractor.heard(samples)
    let good = ReelCriteria.isAllChinese(heard, syllables: SpeechPace.syllables(samples))
    print("\n== \(url.lastPathComponent): \(good ? "all Chinese" : "left out"), \(String(format: "%.1f", -t.timeIntervalSinceNow))s")
    if good { print("  text on the picture: \(TextCover.plan(try await TextFinder.looks(url)).map { "\($0.covers.count) covers" } ?? "can't be hidden, left out")") }
    for l in CaptionExtractor.lines(from: heard) { print(String(format: "  %5.1f-%5.1f  ", l.start, l.end) + l.text) }
}
