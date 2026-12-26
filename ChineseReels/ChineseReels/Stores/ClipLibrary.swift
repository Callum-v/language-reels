import Foundation
import Observation
import os

/// Loads the clip manifest: bundled Resources/manifest.json, then an optional remote
/// manifest (cached in Documents so it keeps working offline). Remote clips override
/// bundled clips with the same id. A clip whose `video.file` isn't bundled falls back
/// to `video.url` via `Clip.playableURL`.
@Observable @MainActor
final class ClipLibrary {
    var clips: [Clip] = []
    var isLoading = false
    var errorMessage: String?

    var manifestURLString: String {
        didSet { UserDefaults.standard.set(manifestURLString, forKey: Self.urlKey) }
    }

    private var loadGeneration = 0
    /// Next manifest shard (absolute), from the last loaded shard's "next" link.
    private(set) var nextShardURL: URL?
    private var isLoadingMore = false
    /// Hosted paged feed used when no manifest URL is set in Settings ("" = bundled clips only).
    static let defaultFeedURL = ""
    private static let urlKey = "manifestURL"
    private static let cacheName = "remote-manifest.json"
    private let log = Logger(subsystem: "ChineseReels", category: "ClipLibrary")

    init() {
        manifestURLString = UserDefaults.standard.string(forKey: Self.urlKey) ?? Self.defaultFeedURL
    }

    func clip(id: String) -> Clip? {
        clips.first { $0.id == id }
    }

    func load() async {
        // A newer load supersedes any load still in flight, so results can't overlap.
        loadGeneration += 1
        let generation = loadGeneration
        isLoading = true
        errorMessage = nil
        defer { if generation == loadGeneration { isLoading = false } }

        var byID: [String: Clip] = [:]
        var next: URL?
        var problems: [String] = []

        // 1. Bundled manifest.
        if let url = Bundle.main.url(forResource: "manifest", withExtension: "json", subdirectory: "Resources")
            ?? Bundle.main.url(forResource: "manifest", withExtension: "json") {
            do {
                let manifest = try Self.decode(Data(contentsOf: url))
                for clip in manifest.clips { byID[clip.id] = clip }
            } catch {
                log.error("Bundled manifest failed: \(String(describing: error))")
                problems.append("Bundled clips couldn't be read: \(Self.describe(error))")
            }
        } else {
            log.info("No bundled manifest.json")
        }

        // 2. Remote manifest (with offline cache).
        let trimmed = manifestURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            var remote: Manifest?
            if let url = URL(string: trimmed), url.scheme?.lowercased() == "https" {
                do {
                    var request = URLRequest(url: url)
                    request.cachePolicy = .reloadIgnoringLocalCacheData
                    request.timeoutInterval = 20
                    let (data, response) = try await URLSession.shared.data(for: request)
                    if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                        throw URLError(.badServerResponse)
                    }
                    let manifest = try Self.decode(data)
                    try? data.write(to: Persistence.url(Self.cacheName), options: .atomic)
                    remote = manifest
                    next = manifest.next.flatMap { URL(string: $0, relativeTo: url)?.absoluteURL }
                } catch {
                    log.error("Remote manifest failed: \(String(describing: error))")
                    problems.append("Couldn't load clips from the manifest URL: \(Self.describe(error))")
                }
            } else {
                problems.append("The manifest URL must be a valid https:// link.")
            }

            if remote == nil, let data = try? Data(contentsOf: Persistence.url(Self.cacheName)) {
                // Offline: only keep cached clips whose video is bundled; streamed ones can't play.
                remote = (try? Self.decode(data)).map { m in
                    Manifest(version: m.version, clips: m.clips.filter { $0.video?.file != nil })
                }
                if remote != nil { log.info("Using cached remote manifest (offline)") }
            }
            for clip in remote?.clips ?? [] { byID[clip.id] = clip }
        }

        guard generation == loadGeneration else { return }
        nextShardURL = next
        // Real-people clips first, generated TTS placeholders last; then by level.
        clips = byID.values.sorted {
            let g0 = Self.isGenerated($0), g1 = Self.isGenerated($1)
            if g0 != g1 { return !g0 }
            let a = $0.level ?? Int.max, b = $1.level ?? Int.max
            return a != b ? a < b : $0.id < $1.id
        }
        if clips.isEmpty && problems.isEmpty { problems.append("No clips found.") }
        errorMessage = problems.isEmpty ? nil : problems.joined(separator: "\n")
    }

    // MARK: - Paged feed

    /// Fetches the next manifest shard and appends its new clips (shuffled) to the end of `clips`.
    /// No-op when there is no next shard, a fetch is running, or the network is down: the feed
    /// then keeps reshuffling what it already has (bundled clips at minimum).
    func loadMore() async {
        guard let url = nextShardURL, !isLoadingMore else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        let generation = loadGeneration
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 20
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw URLError(.badServerResponse)
            }
            let shard = try Self.decode(data)
            guard generation == loadGeneration else { return }
            let known = Set(clips.map(\.id))
            clips += shard.clips.filter { !known.contains($0.id) }.shuffled()
            nextShardURL = shard.next.flatMap { URL(string: $0, relativeTo: url)?.absoluteURL }
        } catch {
            log.error("Next shard failed: \(String(describing: error))")
        }
    }

    // MARK: - Endless feed

    /// Generated TTS placeholders (`sample-` / `tts-` ids); everything else is a real-people clip.
    nonisolated static func isGenerated(_ clip: Clip) -> Bool {
        clip.id.hasPrefix("sample-") || clip.id.hasPrefix("tts-")
    }

    /// A fresh shuffle of every clip for the next lap of the endless feed: real clips
    /// (shuffled) first, generated ones (shuffled) after. If the lap would open with
    /// `previousID` (the clip the last lap ended on), that clip is swapped further in
    /// so the same reel never plays twice in a row across the boundary.
    func reshuffled(avoidingFirst previousID: String?) -> [Clip] {
        var real = clips.filter { !Self.isGenerated($0) }.shuffled()
        var generated = clips.filter { Self.isGenerated($0) }.shuffled()
        if real.isEmpty { swap(&real, &generated) }
        var lap = real + generated
        if lap.count > 1, lap.first?.id == previousID {
            // Prefer a swap inside the real group so real clips still lead the lap.
            let j = real.count > 1 ? Int.random(in: 1..<real.count) : 1
            lap.swapAt(0, j)
        }
        return lap
    }

    // MARK: - Helpers

    private nonisolated static func decode(_ data: Data) throws -> Manifest {
        try JSONDecoder().decode(Manifest.self, from: data)
    }

    private nonisolated static func describe(_ error: Error) -> String {
        switch error {
        case DecodingError.keyNotFound(let key, let ctx):
            return "missing \"\(key.stringValue)\" at \(path(ctx))"
        case DecodingError.typeMismatch(_, let ctx), DecodingError.valueNotFound(_, let ctx):
            return "bad value at \(path(ctx))"
        case DecodingError.dataCorrupted(let ctx):
            return "invalid JSON (\(ctx.debugDescription))"
        default:
            return error.localizedDescription
        }
    }

    private nonisolated static func path(_ ctx: DecodingError.Context) -> String {
        let p = ctx.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue }.joined(separator: ".")
        return p.isEmpty ? "root" : p
    }
}
