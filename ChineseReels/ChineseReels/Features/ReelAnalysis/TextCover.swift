import CoreGraphics

/// Where one moment of a reel has text and faces. Shares of the picture, origin top left.
struct TextLook: Codable, Equatable, Sendable {
    var time: Double
    var text: [CGRect] = []
    var faces: [CGRect] = []
}

/// How a reel is shown so that its own text isn't seen. The video file stays as it is: this is applied while it plays.
struct TextCover: Codable, Equatable, Sendable {
    /// Dark edges, above and below the part without text. Shares of the picture, origin top left. They stay put for the whole reel.
    var covers: [CGRect] = []
    /// The part of the picture that fills the reel's place on screen. May reach past the top and bottom, where covers go on.
    var window = CGRect(x: 0, y: 0.144, width: 1, height: 0.712)

    /// Height of the window for its width, in shares.
    /// shortcut: made for 9:16 reels on a tall iPhone, other shapes lose more of the picture; pass the sizes in if those matter.
    /// The place on screen is 1.27 times as high as wide, a reel 1.78 times.
    private static let shape = 0.712
    /// Text smaller than this can't be read on a phone.
    private static let smallest = 0.009

    /// Nil: this reel's text can't be hidden well, leave the reel out.
    static func plan(_ looks: [TextLook]) -> TextCover? {
        guard !looks.isEmpty else { return nil }
        // Room around the letters, also for lines the reader missed or that come between two looks.
        let text = merged(looks.flatMap(\.text).filter { $0.height >= smallest })
        // From the eyes to the mouth, of the people the reel is about.
        var faces = looks.flatMap { look in
            let largest = look.faces.map(\.height).max() ?? 0
            return look.faces.filter { $0.height > largest * 0.6 }.map { $0.insetBy(dx: $0.width * 0.12, dy: $0.height * 0.12) }
        }
        // Without people the middle is what matters.
        if faces.isEmpty { faces = [CGRect(x: 0.4, y: 0.4, width: 0.2, height: 0.2)] }
        let tops = [0] + text.map(\.maxY), bottoms = [1] + text.map(\.minY)
        var best: (cost: Double, cover: TextCover)?
        for width in stride(from: 1, to: 0.59, by: -0.05) {
            let height = width * shape
            for x in stride(from: 0, through: 1 - width + 0.001, by: 0.05) {
                let seen = text.filter { $0.maxX > x && $0.minX < x + width }
                for top in tops {
                    for bottom in bottoms where bottom - top > height * 0.55 {
                        let open = CGRect(x: x, y: top, width: width, height: bottom - top)
                        guard !seen.contains(where: { $0.minY < bottom - 0.001 && $0.maxY > top + 0.001 }) else { continue }
                        // A tall opening shows the part around the faces.
                        let shown = min(height, open.height)
                        let middle = faces.map(\.midY).reduce(0, +) / Double(faces.count) + height * 0.05
                        let y = min(max(middle - shown / 2, top), bottom - shown)
                        let view = CGRect(x: x, y: y, width: width, height: shown)
                        let lost = Double(faces.filter { !view.contains($0) }.count) / Double(faces.count)
                        guard lost <= 0.1 else { continue }
                        let cost = (1 - shown / height) + 0.8 * (1 - width) + 2 * lost + 0.1 * abs(view.midX - 0.5)
                        guard cost < best?.cost ?? .infinity else { continue }
                        // What stays dark is shared out above and below.
                        let above = (height - shown) / 2
                        let window = CGRect(x: x, y: y - above, width: width, height: height)
                        let covers = above > 0 ? [window.minY, view.maxY].map { CGRect(x: x, y: $0, width: width, height: above) } : []
                        best = (cost, TextCover(covers: covers, window: window))
                    }
                }
            }
        }
        return best?.cover
    }

    /// Boxes with room around them; those that touch become one.
    private static func merged(_ boxes: [CGRect]) -> [CGRect] {
        var out: [(box: CGRect, caption: Bool)] = []
        for text in boxes {
            var box = text.insetBy(dx: -max(0.02, text.height / 2), dy: -min(0.03, max(0.018, text.height * 0.4)))
            // Short and small wherever it is seen: a logo, a price tag, a screen. That belongs to the scene.
            var caption = text.height > 0.022 || text.width > 0.11
            while let i = out.firstIndex(where: { $0.box.intersects(box) }) {
                let other = out.remove(at: i)
                box = box.union(other.box)
                caption = caption || other.caption
            }
            out.append((box, caption))
        }
        return out.filter(\.caption).map(\.box)
    }
}
