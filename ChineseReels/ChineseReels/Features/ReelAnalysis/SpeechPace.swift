import AVFoundation

/// How fast someone talks, from the sound alone: no words are recognised, so it takes milliseconds.
/// In Mandarin one syllable is one character, so counting syllables gives characters per second.
/// No app types in here, so tools/reel-check can run it on the Mac.
enum SpeechPace {
    static let rate = 16_000.0

    /// Syllables per second while talking. Nil when hardly anyone speaks. Only for comparing reels: against
    /// Apple's transcriber on those 52 reels the order mostly agrees (rank correlation 0.67), the values don't.
    static func pace(_ samples: [Float]) -> Double? {
        let loud = loudness(samples)
        let syllables = peaks(loud)
        guard Double(syllables.count) >= max(5, Double(loud.count) * 0.01 * 0.4) else { return nil }
        // Pauses don't count as talking.
        let talking = zip(syllables, syllables.dropFirst()).reduce(0.2) { $0 + min(Double($1.1 - $1.0) * 0.01, 0.4) }
        return Double(syllables.count) / talking
    }

    /// When each syllable is said, in seconds.
    static func syllables(_ samples: [Float]) -> [Double] { peaks(loudness(samples)).map { Double($0) * 0.01 } }

    /// Loudness in dB every 10 ms, in the 400-2500 Hz band where vowels stand out from music and rumble.
    private static func loudness(_ samples: [Float]) -> [Float] {
        let low = 1 - exp(-2 * Float.pi * 400 / Float(rate)), high = 1 - exp(-2 * Float.pi * 2500 / Float(rate))
        let hop = Int(rate / 100)
        var rumble: Float = 0, band: Float = 0, smooth: Float = 0, energy: Float = 0, n = 0
        var out: [Float] = []
        samples.withUnsafeBufferPointer { samples in
            for x in samples {
                rumble += low * (x - rumble)
                band += high * (x - rumble - band)
                smooth += high * (band - smooth)
                energy += smooth * smooth
                n += 1
                if n == hop { out.append(energy / Float(hop)); energy = 0; n = 0 }
            }
        }
        return average(average(out)).map { 10 * log10($0 + 1e-9) }
    }

    /// Mean of each value and its two neighbours on either side.
    private static func average(_ v: [Float]) -> [Float] {
        v.indices.map { i in
            let near = v[max(0, i - 2)...min(v.count - 1, i + 2)]
            return near.reduce(0, +) / Float(near.count)
        }
    }

    /// Bumps at least 1.5 dB high, within 22 dB of the loudest parts.
    private static func peaks(_ loud: [Float]) -> [Int] {
        guard loud.count > 20 else { return [] }
        let floor = loud.sorted()[loud.count * 95 / 100] - 22
        var out: [Int] = [], top = loud[0], at = 0, bottom = loud[0], rising = true
        for (i, v) in loud.enumerated() {
            if rising {
                if v > top { top = v; at = i } else if v < top - 1.5 {
                    if top > floor { out.append(at) }
                    rising = false; bottom = v
                }
            } else if v < bottom { bottom = v } else if v > bottom + 1.5 { rising = true; top = v; at = i }
        }
        return out
    }

    /// The soundtrack as mono samples. Audio-only files from video sites can be fragmented MP4,
    /// which AVAudioFile can't open, so this goes through AVAssetReader.
    static func samples(of file: URL, seconds: Double = 30) async throws -> [Float] {
        let asset = AVURLAsset(url: file)
        guard let track = try await asset.loadTracks(withMediaType: .audio).first else { return [] }
        return try await Decoder.shared.samples(of: track, in: asset, seconds: seconds)
    }

    /// Reels are checked several at a time, but many audio readers at once deadlock: this runs one after the other.
    private actor Decoder {
        static let shared = Decoder()

        func samples(of track: AVAssetTrack, in asset: AVAsset, seconds: Double) throws -> [Float] {
            let reader = try AVAssetReader(asset: asset)
            let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: rate, AVNumberOfChannelsKey: 1,
                AVLinearPCMBitDepthKey: 32, AVLinearPCMIsFloatKey: true, AVLinearPCMIsNonInterleaved: false])
            reader.timeRange = CMTimeRange(start: .zero, duration: CMTime(seconds: seconds, preferredTimescale: 600))
            reader.add(output)
            guard reader.startReading() else { throw reader.error ?? CocoaError(.fileReadCorruptFile) }
            var out: [Float] = []
            while let buffer = output.copyNextSampleBuffer(), let block = CMSampleBufferGetDataBuffer(buffer) {
                let count = CMBlockBufferGetDataLength(block) / MemoryLayout<Float>.size
                out += [Float](unsafeUninitializedCapacity: count) { p, n in
                    n = CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: count * 4, destination: p.baseAddress!) == noErr ? count : 0
                }
            }
            if reader.status == .failed { throw reader.error ?? CocoaError(.fileReadCorruptFile) }
            return out
        }
    }
}
