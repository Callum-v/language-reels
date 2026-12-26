#if canImport(SwiftUI)
import SwiftUI
import DiscoverCore

extension Path {
    /// Builds a path from glyph commands, scaled from the 1024-unit glyph box into `size`.
    init(commands: [PathCommand], in size: CGSize) {
        let s = min(size.width, size.height) / CharacterStrokes.glyphSize
        let dx = (size.width - CharacterStrokes.glyphSize * s) / 2
        let dy = (size.height - CharacterStrokes.glyphSize * s) / 2
        func p(_ q: StrokePoint) -> CGPoint { CGPoint(x: q.x * s + dx, y: q.y * s + dy) }
        self.init()
        for c in commands {
            switch c {
            case .move(let a): move(to: p(a))
            case .line(let a): addLine(to: p(a))
            case .quad(let c1, let a): addQuadCurve(to: p(a), control: p(c1))
            case .cubic(let c1, let c2, let a): addCurve(to: p(a), control1: p(c1), control2: p(c2))
            case .close: closeSubpath()
            }
        }
    }

    init(polyline: [StrokePoint], in size: CGSize) {
        var cmds: [PathCommand] = []
        if let f = polyline.first { cmds.append(.move(f)) }
        cmds += polyline.dropFirst().map { .line($0) }
        self.init(commands: cmds, in: size)
    }
}

/// Animated stroke-order diagram on a 米字格 practice grid.
/// Each stroke is drawn as a thick brush moving along its median, clipped to the stroke's outline.
public struct StrokeOrderView: View {
    public let strokes: CharacterStrokes
    public var autoplay: Bool
    public var loops: Bool
    /// Seconds per 1,000 glyph units of brush travel.
    public var speed: Double
    public var showsControls: Bool
    public var inkColor: Color
    public var highlightColor: Color

    @State private var startDate = Date()
    @State private var pausedAt: Double? = nil
    @State private var manualStep: Int? = nil

    public init(strokes: CharacterStrokes, autoplay: Bool = true, loops: Bool = true, speed: Double = 0.55,
                showsControls: Bool = true, inkColor: Color = .primary, highlightColor: Color = DiscoverTheme.accent) {
        self.strokes = strokes; self.autoplay = autoplay; self.loops = loops; self.speed = speed
        self.showsControls = showsControls; self.inkColor = inkColor; self.highlightColor = highlightColor
    }

    /// Start/end time of each stroke within one cycle.
    private var schedule: (spans: [(Double, Double)], total: Double) {
        var t = 0.25, spans: [(Double, Double)] = []
        for len in strokes.medianLengths {
            let d = max(0.28, len / 1000 * speed)
            spans.append((t, t + d)); t += d + 0.12
        }
        return (spans, t + 1.2)   // hold the finished character before looping
    }

    public var body: some View {
        VStack(spacing: 14) {
            TimelineView(.animation(paused: !autoplay || pausedAt != nil || manualStep != nil)) { ctx in
                let elapsed = pausedAt ?? ctx.date.timeIntervalSince(startDate)
                Canvas { gc, size in
                    drawGrid(&gc, size)
                    draw(&gc, size, progress: progress(at: elapsed))
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white.opacity(0.04)))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.10)))
            .contentShape(Rectangle())
            .onTapGesture { replay() }
            .accessibilityLabel("Stroke order for \(String(strokes.character)), \(strokes.strokeCount) strokes")

            if showsControls { controls }
        }
    }

    private var controls: some View {
        HStack(spacing: 18) {
            Button { step(-1) } label: { Image(systemName: "backward.end.fill") }
            Button { replay() } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.title3.weight(.semibold))
                    .frame(width: 48, height: 48)
                    .background(DiscoverTheme.heroGradient, in: Circle())
                    .foregroundStyle(.white)
            }
            Button { step(1) } label: { Image(systemName: "forward.end.fill") }
        }
        .buttonStyle(PressableStyle())
        .font(.body.weight(.semibold))
        .foregroundStyle(.secondary)
        .overlay(alignment: .trailing) {
            Text(manualStep.map { "\($0)/\(strokes.strokeCount)" } ?? "\(strokes.strokeCount) strokes")
                .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                .offset(x: 90)
        }
    }

    /// Progress in strokes: 2.5 = two strokes done, third half drawn.
    private func progress(at elapsed: Double) -> Double {
        if let manualStep { return Double(manualStep) }
        if !autoplay && pausedAt == nil { return Double(strokes.strokeCount) }
        let (spans, total) = schedule
        let t = loops ? elapsed.truncatingRemainder(dividingBy: total) : min(elapsed, total)
        var done = 0.0
        for (a, b) in spans {
            if t >= b { done += 1 } else if t > a {
                let x = (t - a) / (b - a)
                return done + x * x * (3 - 2 * x)   // smoothstep: brush eases in and out
            } else { break }
        }
        return done
    }

    private func drawGrid(_ gc: inout GraphicsContext, _ size: CGSize) {
        let w = size.width, h = size.height
        var guides = Path()
        guides.move(to: CGPoint(x: w / 2, y: 0)); guides.addLine(to: CGPoint(x: w / 2, y: h))
        guides.move(to: CGPoint(x: 0, y: h / 2)); guides.addLine(to: CGPoint(x: w, y: h / 2))
        guides.move(to: .zero); guides.addLine(to: CGPoint(x: w, y: h))
        guides.move(to: CGPoint(x: w, y: 0)); guides.addLine(to: CGPoint(x: 0, y: h))
        gc.stroke(guides, with: .color(highlightColor.opacity(0.18)), style: StrokeStyle(lineWidth: 1, dash: [4, 5]))
    }

    private func draw(_ gc: inout GraphicsContext, _ size: CGSize, progress: Double) {
        let brush = min(size.width, size.height) / CharacterStrokes.glyphSize * 150
        for i in 0..<strokes.strokeCount {
            let outline = Path(commands: strokes.outlines[i], in: size)
            // Ghost of the whole character.
            gc.fill(outline, with: .color(inkColor.opacity(0.10)))
            let local = progress - Double(i)
            if local >= 1 {
                gc.fill(outline, with: .color(inkColor))
            } else if local > 0 {
                var layer = gc
                layer.clip(to: outline)
                let median = Path(polyline: strokes.medians[i], in: size).trimmedPath(from: 0, to: local)
                layer.stroke(median, with: .color(highlightColor),
                             style: StrokeStyle(lineWidth: brush, lineCap: .round, lineJoin: .round))
            }
        }
    }

    private func replay() {
        Haptics.tap()
        manualStep = nil; pausedAt = nil; startDate = Date()
    }

    private func step(_ delta: Int) {
        Haptics.tap()
        let current = manualStep ?? (delta > 0 ? 0 : strokes.strokeCount)
        withAnimation(DiscoverTheme.spring) {
            manualStep = min(max(current + delta, 0), strokes.strokeCount)
        }
    }
}

/// Stroke order for every character in a word, side by side (swipe when long).
public struct WordStrokesView: View {
    public let word: String
    public var library: StrokeLibrary

    public init(word: String, library: StrokeLibrary = .shared) {
        self.word = word; self.library = library
    }

    public var body: some View {
        let chars = library.strokes(forWord: word)
        if chars.isEmpty {
            Text("No stroke data for \(word)").font(.footnote).foregroundStyle(.secondary)
        } else if chars.count == 1 {
            StrokeOrderView(strokes: chars[0])
        } else {
            TabView {
                ForEach(Array(chars.enumerated()), id: \.offset) { _, c in
                    StrokeOrderView(strokes: c).padding(.horizontal, 24).padding(.bottom, 40)
                }
            }
            #if os(iOS)
            .tabViewStyle(.page(indexDisplayMode: .always))
            #endif
            .frame(minHeight: 380)
        }
    }
}
#endif
