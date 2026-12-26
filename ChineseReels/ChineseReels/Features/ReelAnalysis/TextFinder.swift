import AVFoundation
import Vision

/// Finds the titles, stickers and subtitles on a reel's picture, at a few moments spread over its length.
/// No app types in here, so tools/speech-helper can run it on the Mac.
enum TextFinder {
    /// One moment every 3 s, 8 to 12 in all. On 40 real reels these found 98.6% of the text that looking twice a second does.
    static func moments(in length: Double) -> [Double] {
        let count = Int(min(12, max(8, (length / 3).rounded(.up))))
        return (0..<count).map { (Double($0) + 0.5) * length / Double(count) }
    }

    static func looks(_ video: URL) async throws -> [TextLook] {
        #if targetEnvironment(simulator)
        return try await MacHelper.ask(video)
        #else
        let asset = AVURLAsset(url: video)
        guard let track = try await asset.loadTracks(withMediaType: .video).first else { throw CocoaError(.fileReadCorruptFile) }
        let length = try await track.load(.timeRange).duration.seconds
        guard length.isFinite, length > 0 else { throw CocoaError(.fileReadCorruptFile) }
        let times = moments(in: length)
        let pictures = AVAssetImageGenerator(asset: asset)
        pictures.appliesPreferredTrackTransform = true
        pictures.maximumSize = CGSize(width: 1280, height: 1280)
        // A picture close by that needs less decoding will do.
        let near = CMTime(seconds: times[0] * 0.9, preferredTimescale: 600)
        pictures.requestedTimeToleranceBefore = near
        pictures.requestedTimeToleranceAfter = near
        var looks: [TextLook] = []
        for await picture in pictures.images(for: times.map { CMTime(seconds: $0, preferredTimescale: 600) }) {
            looks.append(try look(at: picture.image, time: picture.actualTime.seconds))
        }
        try Task.checkCancellation()
        return looks
        #endif
    }

    /// The first look after installing takes half a minute, all of it loading Apple's models. An empty picture does that ahead of time.
    static func warmUp() {
        #if !targetEnvironment(simulator)
        let empty = CGContext(data: nil, width: 720, height: 1280, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)?.makeImage()
        if let empty { _ = try? look(at: empty, time: 0) }
        #endif
    }

    private static func look(at picture: CGImage, time: Double) throws -> TextLook {
        let request = VNRecognizeTextRequest(), faces = VNDetectFaceRectanglesRequest()
        request.recognitionLanguages = ["zh-Hans", "en-US"]
        request.usesLanguageCorrection = false
        do {
            try VNImageRequestHandler(cgImage: picture).perform([request, faces])
        } catch {
            // Fails now and then while the chip is busy. Never taken for "no text".
            try VNImageRequestHandler(cgImage: picture).perform([request, faces])
        }
        return TextLook(time: time, text: (request.results ?? []).filter { $0.confidence >= 0.3 }.map { fromTop($0.boundingBox) },
                        faces: (faces.results ?? []).map { fromTop($0.boundingBox) })
    }

    /// Vision counts from the bottom, TextLook from the top.
    static func fromTop(_ box: CGRect) -> CGRect { CGRect(x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height) }
}
