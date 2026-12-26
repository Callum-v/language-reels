import AVFoundation
import NaturalLanguage
import Speech

/// One timed line of Chinese heard in a video.
struct CaptionLine: Equatable, Codable, Sendable {
    var start: Double
    var end: Double
    var text: String
}

/// Turns the Mandarin spoken in a reel into timed lines with Apple's speech recognition, on the device.
/// Text drawn on the picture is never read. Nothing is uploaded.
/// No app types in here, so tools/reel-check and tools/speech-helper can run it on the Mac.
enum CaptionExtractor {
    /// This device can never do it: it needs iOS 26 and Apple's speech model.
    enum SpeechError: Error { case unavailable }

    /// Usually one character.
    struct Piece: Codable, Sendable { var text: String; var start: Double; var end: Double; var confidence: Double }

    /// What Apple's Mandarin model hears. English comes back as badly spelled Latin letters.
    static func heard(_ sound: URL) async throws -> [Piece] {
        guard #available(iOS 26, macOS 26, *), SpeechTranscriber.isAvailable,
              let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: "zh_CN"))
        else { throw SpeechError.unavailable }
        let transcriber = SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [],
                                            attributeOptions: [.audioTimeRange, .transcriptionConfidence])
        // First use downloads Apple's Mandarin model.
        if let install = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            try await install.downloadAndInstall()
        }
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        async let pieces: [Piece] = transcriber.results.reduce(into: []) { all, result in
            for run in result.text.runs {
                guard let range = run.audioTimeRange else { continue }
                all.append(Piece(text: String(result.text[run.range].characters), start: range.start.seconds,
                                 end: range.end.seconds, confidence: run.transcriptionConfidence ?? 1))
            }
        }
        if let end = try await analyzer.analyzeSequence(from: AVAudioFile(forReading: sound)) {
            try await analyzer.finalizeAndFinish(through: end)
        } else {
            await analyzer.cancelAndFinishNow()
        }
        return try await pieces
    }

    /// Mono samples as a file the recogniser can open.
    static func write(_ samples: [Float], to file: URL) throws {
        let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: SpeechPace.rate, channels: 1, interleaved: false)!
        guard !samples.isEmpty, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)) else { throw CocoaError(.fileWriteUnknown) }
        buffer.frameLength = buffer.frameCapacity
        samples.withUnsafeBufferPointer { buffer.floatChannelData![0].update(from: $0.baseAddress!, count: samples.count) }
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: SpeechPace.rate, AVNumberOfChannelsKey: 1,
                                       AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false]
        try AVAudioFile(forWriting: file, settings: settings).write(from: buffer)
    }

    /// The pieces heard in these samples. The Mac does it for the simulator.
    static func heard(_ samples: [Float]) async throws -> [Piece] {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString + ".wav")
        defer { try? FileManager.default.removeItem(at: file) }
        try write(samples, to: file)
        #if targetEnvironment(simulator)
        return try await MacHelper.ask(file)
        #else
        return try await heard(file)
        #endif
    }

    /// Lines end at punctuation, at a pause between words, or when they get long.
    static func lines(from pieces: [Piece]) -> [CaptionLine] {
        let spoken = pieces.filter { !$0.text.allSatisfy(\.isWhitespace) }
        guard !spoken.isEmpty else { return [] }
        let lengths = spoken.map { $0.end - $0.start }.sorted()
        let usual = lengths[lengths.count / 2]
        let words = wordStarts(spoken)
        var out: [CaptionLine] = []
        var open = false
        for (i, piece) in spoken.enumerated() {
            let text = piece.text.trimmingCharacters(in: .whitespacesAndNewlines)
            let mark = text.allSatisfy(\.isPunctuation)
            // Apple counts a pause as part of the character after it.
            let paused = piece.end - piece.start >= max(0.55, usual * 2.5)
            let start = paused ? piece.end - max(usual, 0.2) : piece.start
            if mark {
                if open { out[out.count - 1].text += text; open = !text.contains { "，。！？；,.!?".contains($0) } }
                continue
            }
            let line = out.last?.text ?? ""
            let long = line.count >= 16 && !"吗呢吧啊了的".contains(text) && spoken.count - i >= 4
            let silent = piece.start - (out.last?.end ?? 0) >= 0.5
            if open, words.contains(i), line.count >= 2, paused || silent || long { open = false }
            if open {
                let joint = line.last?.isASCII == true && line.last?.isLetter == true && text.first?.isASCII == true && piece.text.first?.isWhitespace == true
                out[out.count - 1].text += (joint ? " " : "") + text
                out[out.count - 1].end = piece.end
            } else {
                out.append(CaptionLine(start: start, end: piece.end, text: text))
                open = true
            }
        }
        return out.filter { $0.text.contains(where: isHan) }
    }

    /// Pieces that begin a word, so 铁路 never ends up on two lines.
    private static func wordStarts(_ pieces: [Piece]) -> Set<Int> {
        var text = "", starts: [String.Index: Int] = [:], at: [Int] = []
        for piece in pieces { at.append(text.count); text += piece.text }
        for (i, offset) in at.enumerated() { starts[text.index(text.startIndex, offsetBy: offset)] = i }
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = text
        tokenizer.setLanguage(.simplifiedChinese)
        return Set(tokenizer.tokens(for: text.startIndex..<text.endIndex).compactMap { starts[$0.lowerBound] })
    }

    static func isHan(_ c: Character) -> Bool {
        c.unicodeScalars.allSatisfy { (0x4E00...0x9FFF).contains($0.value) || (0x3400...0x4DBF).contains($0.value) }
    }
}
