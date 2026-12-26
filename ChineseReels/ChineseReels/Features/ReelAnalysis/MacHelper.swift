#if targetEnvironment(simulator)
import Foundation

/// The simulator has no speech recognition and no Neural Engine, so tools/speech-helper on the Mac does that work there,
/// with the same code the iPhone runs itself. Files pass through a shared folder.
enum MacHelper {
    private static let folder = ProcessInfo.processInfo.environment["SIMULATOR_HOST_HOME"].map { URL(filePath: $0).appending(path: "Library/Caches/ChineseReelsSpeech") }

    private static func runs() -> Bool {
        let date = folder.flatMap { (try? FileManager.default.attributesOfItem(atPath: $0.appending(path: "alive").path))?[.modificationDate] as? Date }
        return date.map { $0.timeIntervalSinceNow > -10 } ?? false
    }

    /// Hands over the file and waits for the answer.
    static func ask<Answer: Decodable>(_ file: URL) async throws -> Answer {
        guard let folder, runs() else { throw CaptionExtractor.SpeechError.unavailable }
        let name = UUID().uuidString, files = FileManager.default
        let half = folder.appending(path: name + ".half"), answer = folder.appending(path: name + ".json")
        try files.copyItem(at: file, to: half)
        try files.moveItem(at: half, to: folder.appending(path: name).appendingPathExtension(file.pathExtension))
        while !files.fileExists(atPath: answer.path) {
            guard runs() else { throw CaptionExtractor.SpeechError.unavailable }
            try await Task.sleep(for: .milliseconds(20))
        }
        defer { try? files.removeItem(at: answer) }
        // An empty answer means it failed.
        return try JSONDecoder().decode(Answer.self, from: Data(contentsOf: answer))
    }
}
#endif
