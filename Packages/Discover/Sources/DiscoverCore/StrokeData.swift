import Foundation

/// A point in Make Me a Hanzi's coordinate space, already flipped to y-down:
/// the glyph box is 1024 x 1024 with the origin at the top-left (`y = 900 - rawY`).
public struct StrokePoint: Hashable, Sendable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }

    public func distance(to other: StrokePoint) -> Double {
        ((x - other.x) * (x - other.x) + (y - other.y) * (y - other.y)).squareRoot()
    }
}

/// One drawing command of a stroke outline. Coordinates are y-down (see `StrokePoint`).
public enum PathCommand: Hashable, Sendable {
    case move(StrokePoint)
    case line(StrokePoint)
    case quad(control: StrokePoint, to: StrokePoint)
    case cubic(c1: StrokePoint, c2: StrokePoint, to: StrokePoint)
    case close
}

/// Stroke-order data for one character.
public struct CharacterStrokes: Hashable, Sendable {
    public static let glyphSize: Double = 1024

    public let character: Character
    /// Filled outline of each stroke, in writing order.
    public let outlines: [[PathCommand]]
    /// Centre line of each stroke, in drawing direction. Animate a thick line along it, clipped to the outline.
    public let medians: [[StrokePoint]]

    public var strokeCount: Int { outlines.count }

    /// Length of each median polyline (glyph units); use it to give long strokes more time.
    public var medianLengths: [Double] {
        medians.map { pts in zip(pts, pts.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) } }
    }

    public init(character: Character, outlines: [[PathCommand]], medians: [[StrokePoint]]) {
        self.character = character
        self.outlines = outlines
        self.medians = medians
    }

    /// Builds from raw Make Me a Hanzi values (SVG path strings, y-up medians).
    public init?(character: Character, svgStrokes: [String], rawMedians: [[[Double]]]) {
        let outlines = svgStrokes.map(SVGPathParser.parse)
        guard !outlines.isEmpty, outlines.allSatisfy({ !$0.isEmpty }) else { return nil }
        let medians = rawMedians.map { stroke in
            stroke.compactMap { p in p.count >= 2 ? SVGPathParser.flip(p[0], p[1]) : nil }
        }
        self.init(character: character, outlines: outlines, medians: medians)
    }
}

/// Minimal SVG path parser for Make Me a Hanzi outlines (absolute M/L/Q/C/Z; relative forms tolerated).
public enum SVGPathParser {
    /// Make Me a Hanzi glyphs are y-up with the baseline at 900 (`transform="scale(1,-1) translate(0,-900)"`).
    static func flip(_ x: Double, _ y: Double) -> StrokePoint { StrokePoint(x: x, y: 900 - y) }

    public static func parse(_ d: String) -> [PathCommand] {
        var tokens: [String] = []
        var current = ""
        func flush() { if !current.isEmpty { tokens.append(current); current = "" } }
        for ch in d {
            if ch.isLetter && ch != "e" && ch != "E" {
                flush(); tokens.append(String(ch))
            } else if ch == " " || ch == "," || ch == "\n" || ch == "\t" {
                flush()
            } else if ch == "-" && !current.isEmpty && current.last != "e" && current.last != "E" {
                flush(); current.append(ch)
            } else {
                current.append(ch)
            }
        }
        flush()

        var out: [PathCommand] = []
        var i = 0
        var cmd: Character = "M"
        var pen = StrokePoint(x: 0, y: 0)       // raw (y-up) pen position
        var start = pen
        func num() -> Double? {
            guard i < tokens.count, let v = Double(tokens[i]) else { return nil }
            i += 1
            return v
        }
        func pt(relative: Bool) -> StrokePoint? {
            guard let x = num(), let y = num() else { return nil }
            return relative ? StrokePoint(x: pen.x + x, y: pen.y + y) : StrokePoint(x: x, y: y)
        }
        func f(_ p: StrokePoint) -> StrokePoint { flip(p.x, p.y) }

        while i < tokens.count {
            if let c = tokens[i].first, c.isLetter, tokens[i].count == 1 {
                cmd = c; i += 1
                if c == "Z" || c == "z" { out.append(.close); pen = start; continue }
            }
            let rel = cmd.isLowercase
            switch cmd.uppercased() {
            case "M":
                guard let p = pt(relative: rel) else { return out }
                out.append(.move(f(p))); pen = p; start = p
                cmd = rel ? "l" : "L"            // subsequent pairs are implicit line-tos
            case "L":
                guard let p = pt(relative: rel) else { return out }
                out.append(.line(f(p))); pen = p
            case "Q":
                guard let c = pt(relative: rel), let p = pt(relative: rel) else { return out }
                out.append(.quad(control: f(c), to: f(p))); pen = p
            case "C":
                guard let c1 = pt(relative: rel), let c2 = pt(relative: rel), let p = pt(relative: rel) else { return out }
                out.append(.cubic(c1: f(c1), c2: f(c2), to: f(p))); pen = p
            default:
                i += 1                           // unknown token: skip
            }
        }
        return out
    }
}

/// Bundled stroke data: every character of the HSK 1-4 word lists plus the bundled clips (~1,100 chars).
public final class StrokeLibrary: @unchecked Sendable {
    public static let shared = StrokeLibrary()

    private struct Raw: Decodable {
        struct Entry: Decodable { let s: [String]; let m: [[[Double]]] }
        let chars: [String: Entry]
    }

    private let lock = NSLock()
    private var raw: [String: Raw.Entry]?
    private var cache: [Character: CharacterStrokes] = [:]
    private let url: URL?

    /// - Parameter url: a strokes.json; nil uses the copy bundled in this package.
    public init(url: URL? = nil) {
        self.url = url ?? Bundle.module.url(forResource: "strokes", withExtension: "json")
    }

    private func loadIfNeeded() -> [String: Raw.Entry] {
        if let raw { return raw }
        var loaded: [String: Raw.Entry] = [:]
        if let url, let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(Raw.self, from: data) {
            loaded = decoded.chars
        }
        raw = loaded
        return loaded
    }

    public var characterCount: Int { lock.lock(); defer { lock.unlock() }; return loadIfNeeded().count }

    public func contains(_ character: Character) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return loadIfNeeded()[String(character)] != nil
    }

    public func strokes(for character: Character) -> CharacterStrokes? {
        lock.lock(); defer { lock.unlock() }
        if let hit = cache[character] { return hit }
        guard let e = loadIfNeeded()[String(character)],
              let s = CharacterStrokes(character: character, svgStrokes: e.s, rawMedians: e.m) else { return nil }
        cache[character] = s
        return s
    }

    /// Stroke data for each Han character of a word, skipping characters with no data.
    public func strokes(forWord word: String) -> [CharacterStrokes] {
        word.compactMap { strokes(for: $0) }
    }
}
