import Foundation

/// Mirrors docs/schema.md (manifest v1). Unknown keys are ignored by Codable.
struct Manifest: Codable {
    var version: Int
    var clips: [Clip]
    /// Paged feeds: URL of the next manifest shard, relative to this one (absent on the last shard).
    var next: String?
}

struct Clip: Codable, Identifiable, Hashable {
    struct Video: Codable, Hashable {
        var file: String?
        var url: URL?

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            file = try? c.decodeIfPresent(String.self, forKey: .file)
            url = (try? c.decodeIfPresent(String.self, forKey: .url)).flatMap { URL(string: $0) }
        }
    }
    struct Source: Codable, Hashable {
        var name: String?
        var url: URL?
        var license: String?

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            name = try? c.decodeIfPresent(String.self, forKey: .name)
            url = (try? c.decodeIfPresent(String.self, forKey: .url)).flatMap { URL(string: $0) }
            license = try? c.decodeIfPresent(String.self, forKey: .license)
        }
    }

    var id: String
    var title: String
    var titleZh: String?
    var level: Int?
    var duration: Double
    var video: Video?
    var source: Source?
    var segments: [Segment]

    /// Bundled file wins over remote URL. Nil means no playable video (text-only mode).
    var playableURL: URL? {
        if let file = video?.file {
            let name = (file as NSString).deletingPathExtension
            let ext = (file as NSString).pathExtension
            if let u = Bundle.main.url(forResource: name, withExtension: ext.isEmpty ? "mp4" : ext, subdirectory: "Clips")
                ?? Bundle.main.url(forResource: name, withExtension: ext.isEmpty ? "mp4" : ext) {
                return u
            }
        }
        return video?.url
    }

    func segment(at time: Double) -> Segment? {
        segments.last(where: { $0.start <= time + 0.05 }).flatMap { time <= $0.end + 0.6 ? $0 : nil }
    }
}

struct Segment: Codable, Hashable, Identifiable {
    var start: Double
    var end: Double
    var text: String
    var pinyin: String?
    var english: String
    var words: [Word]

    var id: String { "\(start)-\(text)" }
}

struct Word: Codable, Hashable {
    var hanzi: String
    var pinyin: String?
    var english: String?
    var start: Double?
    var end: Double?
    var hsk: Int?
    var punct: Bool?

    var isPunctuation: Bool { punct == true || (pinyin == nil && english == nil) }
}
