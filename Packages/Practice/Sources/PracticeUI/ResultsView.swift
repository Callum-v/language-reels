import SwiftUI
import PracticeCore

/// End-of-session screen: stars, accuracy ring, XP, combo/time, missed words.
struct ResultsView: View {
    let result: PracticeResult
    let onAddToDeck: ((PracticeItem) -> Void)?
    let onRetry: () -> Void
    let onDone: () -> Void

    @State private var appeared = false
    @State private var ringProgress: Double = 0
    @State private var displayedXP = 0
    @State private var added: Set<String> = []
    @State private var feedbackTrigger = 0

    init(result: PracticeResult, onAddToDeck: ((PracticeItem) -> Void)?, onRetry: @escaping () -> Void, onDone: @escaping () -> Void) {
        self.result = result
        self.onAddToDeck = onAddToDeck
        self.onRetry = onRetry
        self.onDone = onDone
    }

    private var headline: String {
        switch result.stars {
        case 3: return "Perfect!"
        case 2: return "Great job"
        case 1: return "Nice work"
        default: return "Keep going"
        }
    }

    private var subheadline: String {
        switch result.stars {
        case 3: return "Every answer right. Flawless."
        case 2: return "You're really getting this."
        case 1: return "Solid progress. A bit more practice will lock it in."
        default: return "Every miss is a word you'll remember next time."
        }
    }

    private var ringColor: Color {
        result.accuracy >= 0.85 ? PracticeTheme.correct : result.accuracy >= 0.6 ? PracticeTheme.almost : PracticeTheme.wrong
    }

    private var uniqueMissed: [PracticeItem] {
        var seen = Set<String>()
        return result.missed.filter { seen.insert($0.hanzi).inserted }
    }

    private var durationText: String {
        let total = max(0, Int(result.duration.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    var body: some View {
        ZStack {
            PracticeBackground(mode: result.mode)

            ScrollView {
                VStack(spacing: 24) {
                    starsRow
                        .padding(.top, 32)

                    VStack(spacing: 6) {
                        Text(headline)
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .foregroundStyle(PracticeTheme.textPrimary)
                        Text(subheadline)
                            .font(.subheadline)
                            .foregroundStyle(PracticeTheme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 12)
                    .animation(PracticeTheme.spring.delay(0.5), value: appeared)

                    HStack(spacing: 14) {
                        accuracyRing
                        xpTile
                    }
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 16)
                    .animation(PracticeTheme.spring.delay(0.6), value: appeared)

                    HStack(spacing: 14) {
                        StatTile(symbol: "flame.fill", tint: PracticeTheme.almost, value: "\(result.bestCombo)", label: "Best combo")
                        StatTile(symbol: "clock.fill", tint: Color(red: 0.42, green: 0.70, blue: 1.0), value: durationText, label: "Time")
                        StatTile(symbol: "checkmark.circle.fill", tint: PracticeTheme.correct, value: "\(result.correct)/\(result.total)", label: "Correct")
                    }
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 16)
                    .animation(PracticeTheme.spring.delay(0.7), value: appeared)

                    if !uniqueMissed.isEmpty {
                        missedSection
                            .opacity(appeared ? 1 : 0)
                            .offset(y: appeared ? 0 : 16)
                            .animation(PracticeTheme.spring.delay(0.8), value: appeared)
                    }

                    VStack(spacing: 12) {
                        PrimaryButton("Continue", systemImage: "arrow.right", gradient: PracticeTheme.gradient(result.mode), action: onDone)
                        Button(action: onRetry) {
                            Label("Practice again", systemImage: "arrow.counterclockwise")
                                .font(.headline)
                                .foregroundStyle(PracticeTheme.textPrimary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .glassCard(radius: 18)
                        }
                        .buttonStyle(PressableStyle())
                    }
                    .padding(.top, 8)
                    .opacity(appeared ? 1 : 0)
                    .animation(PracticeTheme.spring.delay(0.9), value: appeared)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }

            if result.stars == 3 {
                ConfettiBurst()
                    .allowsHitTesting(false)
            }
        }
        .sensoryFeedback(.success, trigger: feedbackTrigger)
        .onAppear {
            guard !appeared else { return }
            appeared = true
            feedbackTrigger += 1
            withAnimation(.easeOut(duration: 1.1).delay(0.6)) {
                ringProgress = result.accuracy
            }
            withAnimation(.easeOut(duration: 1.2).delay(0.7)) {
                displayedXP = result.xp
            }
        }
    }

    // MARK: - Pieces

    private var starsRow: some View {
        HStack(alignment: .bottom, spacing: 14) {
            ForEach(0..<3, id: \.self) { i in
                let filled = i < result.stars
                Image(systemName: filled ? "star.fill" : "star")
                    .font(.system(size: i == 1 ? 58 : 44, weight: .bold))
                    .foregroundStyle(
                        filled
                            ? AnyShapeStyle(LinearGradient(colors: [Color(red: 1.0, green: 0.86, blue: 0.35), Color(red: 1.0, green: 0.58, blue: 0.18)],
                                                           startPoint: .top, endPoint: .bottom))
                            : AnyShapeStyle(Color.white.opacity(0.18))
                    )
                    .shadow(color: filled ? Color.orange.opacity(0.55) : .clear, radius: 14, y: 4)
                    .offset(y: i == 1 ? -10 : 0)
                    .scaleEffect(appeared ? 1 : 0.2)
                    .rotationEffect(.degrees(appeared ? 0 : -40))
                    .opacity(appeared ? 1 : 0)
                    .animation(.spring(response: 0.45, dampingFraction: 0.55).delay(0.15 + Double(i) * 0.18), value: appeared)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(result.stars) of 3 stars")
    }

    private var accuracyRing: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.08), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: ringProgress)
                    .stroke(ringColor, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: ringColor.opacity(0.5), radius: 6)
                Text("\(Int((result.accuracy * 100).rounded()))%")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(PracticeTheme.textPrimary)
            }
            .frame(width: 86, height: 86)
            Text("Accuracy")
                .font(.caption.weight(.medium))
                .foregroundStyle(PracticeTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .glassCard()
    }

    private var xpTile: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(PracticeTheme.gradient(result.mode))
                    .frame(width: 44, height: 44)
                    .shadow(color: Color.black.opacity(0.3), radius: 8, y: 4)
                Image(systemName: "bolt.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
            }
            Text("+\(displayedXP)")
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                .foregroundStyle(PracticeTheme.textPrimary)
                .contentTransition(.numericText(value: Double(displayedXP)))
                .monospacedDigit()
            Text("XP earned")
                .font(.caption.weight(.medium))
                .foregroundStyle(PracticeTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, minHeight: 122)
        .padding(.vertical, 18)
        .glassCard()
    }

    private var missedSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Review these")
                    .font(.headline)
                    .foregroundStyle(PracticeTheme.textPrimary)
                Spacer()
                Text("\(uniqueMissed.count)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(PracticeTheme.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.white.opacity(0.08)))
            }
            VStack(spacing: 0) {
                ForEach(Array(uniqueMissed.enumerated()), id: \.element.hanzi) { index, item in
                    if index > 0 {
                        Divider().overlay(Color.white.opacity(0.06))
                    }
                    missedRow(item)
                }
            }
        }
        .padding(16)
        .glassCard()
    }

    private func missedRow(_ item: PracticeItem) -> some View {
        HStack(spacing: 14) {
            Text(item.hanzi)
                .font(.system(size: 26, weight: .semibold, design: .serif))
                .foregroundStyle(PracticeTheme.textPrimary)
                .frame(minWidth: 44, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.pinyin)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(PracticeTheme.textPrimary.opacity(0.9))
                Text(item.english)
                    .font(.caption)
                    .foregroundStyle(PracticeTheme.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            if let onAddToDeck {
                let isAdded = added.contains(item.hanzi)
                Button {
                    guard !isAdded else { return }
                    onAddToDeck(item)
                    withAnimation(PracticeTheme.snappy) { _ = added.insert(item.hanzi) }
                } label: {
                    Group {
                        if isAdded {
                            Image(systemName: "checkmark")
                                .font(.system(size: 13, weight: .bold))
                                .transition(.scale.combined(with: .opacity))
                        } else {
                            Label("Add", systemImage: "plus")
                                .font(.caption.weight(.bold))
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .foregroundStyle(isAdded ? PracticeTheme.correct : Color.white)
                    .padding(.horizontal, isAdded ? 10 : 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule().fill(isAdded ? PracticeTheme.correct.opacity(0.16) : Color.white.opacity(0.12))
                    )
                }
                .buttonStyle(PressableStyle())
                .disabled(isAdded)
                .sensoryFeedback(.impact(weight: .light), trigger: isAdded)
                .accessibilityLabel(isAdded ? "Added \(item.hanzi)" : "Add \(item.hanzi) to deck")
            }
        }
        .padding(.vertical, 10)
    }
}

/// Small stat tile: icon, value, label.
private struct StatTile: View {
    let symbol: String
    let tint: Color
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(tint)
            Text(value)
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundStyle(PracticeTheme.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(PracticeTheme.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .glassCard(radius: 18)
    }
}

/// A one-shot burst of small rotated capsules, for perfect runs.
private struct ConfettiBurst: View {
    @State private var burst = false
    @State private var fade = false

    private static let colors: [Color] = [
        Color(red: 1.0, green: 0.84, blue: 0.30),
        Color(red: 1.0, green: 0.38, blue: 0.42),
        Color(red: 0.30, green: 0.82, blue: 0.56),
        Color(red: 0.34, green: 0.60, blue: 1.0),
        Color(red: 0.70, green: 0.45, blue: 1.0),
    ]

    private struct Piece {
        let angle: Double
        let distance: CGFloat
        let rotation: Double
        let size: CGSize
        let color: Color
    }

    private static let pieces: [Piece] = (0..<44).map { i in
        // Deterministic pseudo-random spread from the index.
        let golden = 2.399963229728653
        let angle = Double(i) * golden
        let jitter = Double((i * 37) % 100) / 100.0
        return Piece(
            angle: angle,
            distance: CGFloat(120 + 150 * jitter),
            rotation: Double((i * 53) % 360) + 360 * (0.5 + jitter),
            size: CGSize(width: 6 + CGFloat(i % 3) * 2, height: 12 + CGFloat(i % 4) * 3),
            color: ConfettiBurst.colors[i % ConfettiBurst.colors.count]
        )
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(0..<Self.pieces.count, id: \.self) { i in
                    let p = Self.pieces[i]
                    Capsule()
                        .fill(p.color)
                        .frame(width: p.size.width, height: p.size.height)
                        .rotationEffect(.degrees(burst ? p.rotation : 0))
                        .offset(x: burst ? CGFloat(cos(p.angle)) * p.distance : 0,
                                y: burst ? CGFloat(sin(p.angle)) * p.distance + 60 : 0)
                        .scaleEffect(burst ? 1 : 0.3)
                        .opacity(fade ? 0 : (burst ? 1 : 0))
                }
            }
            .position(x: geo.size.width / 2, y: 110)
        }
        .onAppear {
            withAnimation(.spring(response: 0.9, dampingFraction: 0.7).delay(0.6)) { burst = true }
            withAnimation(.easeIn(duration: 0.8).delay(1.5)) { fade = true }
        }
    }
}

#if DEBUG
/// Builds a result by playing a session (PracticeResult has no public memberwise init).
private func previewResult(_ mode: PracticeMode, verdicts: [Verdict]) -> PracticeResult {
    let questions = ListeningQuiz(items: StarterWords.items).questions(count: verdicts.count, seed: 7)
    var session = PracticeSession(mode: mode, questions: questions, startedAt: Date().addingTimeInterval(-97))
    for v in verdicts {
        session.record(v, given: "")
        session.advance()
    }
    return session.result()
}

#Preview("Results · perfect") {
    ResultsView(
        result: previewResult(.listening, verdicts: Array(repeating: .correct, count: 10)),
        onAddToDeck: { _ in }, onRetry: {}, onDone: {}
    )
    .preferredColorScheme(.dark)
}

#Preview("Results · missed") {
    ResultsView(
        result: previewResult(.pinyinTyping, verdicts: [.correct, .correct, .wrong, .correct, .almost, .correct, .correct, .wrong, .correct, .correct]),
        onAddToDeck: { _ in }, onRetry: {}, onDone: {}
    )
    .preferredColorScheme(.dark)
}
#endif
