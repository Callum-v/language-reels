// Lets the iOS simulator use this Mac's speech recognition and text finder: the simulator has neither of Apple's fast ones.
// The app leaves a reel's sound or video in ~/Library/Caches/ChineseReelsSpeech, this answers with what was heard,
// or with where the picture has text. Nothing is uploaded.
//   tools/speech-helper/run.sh      leave it running while you use the simulator
import Foundation

// Another folder can be named, to try a second copy.
let folder = CommandLine.arguments.dropFirst().first.map { URL(filePath: $0) } ?? URL.homeDirectory.appending(path: "Library/Caches/ChineseReelsSpeech")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for old in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
where ["wav", "json", "mp4", "half", "clean"].contains(old.pathExtension) { try? FileManager.default.removeItem(at: old) }

/// Answers with JSON of the same name. An empty answer means it failed.
@Sendable func answer(_ file: URL) async {
    let start = Date(), sound = file.pathExtension == "wav"
    var answer = Data(), note = "done"
    do {
        answer = sound ? try JSONEncoder().encode(try await CaptionExtractor.heard(file)) : try JSONEncoder().encode(try await TextFinder.looks(file))
    } catch { note = "failed: \(error)" }
    try? FileManager.default.removeItem(at: file)
    try? answer.write(to: file.deletingPathExtension().appendingPathExtension("json"), options: .atomic)
    print(sound ? "sound" : "video", String(format: "%.1f s", -start.timeIntervalSinceNow), note)
    fflush(stdout)
}

// The app checks this file's date to see that the helper is there.
Task.detached { while true { try? Data().write(to: folder.appending(path: "alive")); try? await Task.sleep(for: .seconds(2)) } }
Task.detached { TextFinder.warmUp() }
print("Ready for the simulator. Stop with Ctrl-C.")
fflush(stdout)

// All at once: the app never asks for more than a few.
var taken: Set<String> = []
while true {
    for file in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
    where ["wav", "mp4"].contains(file.pathExtension) && taken.insert(file.lastPathComponent).inserted {
        Task.detached { await answer(file) }
    }
    try? await Task.sleep(for: .milliseconds(20))
}
