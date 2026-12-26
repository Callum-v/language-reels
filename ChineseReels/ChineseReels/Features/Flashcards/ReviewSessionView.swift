import SwiftUI
import IncentivesCore
import IncentivesUI

struct ReviewSessionView: View {
    @Environment(DeckStore.self) private var deck
    @Environment(ProgressStore.self) private var progress
    @Environment(IncentivesStore.self) private var incentives
    @Environment(\.dismiss) private var dismiss

    @State private var queue: [String] = []
    @State private var revealed = false
    @State private var reviewedCount = 0
    @State private var startXP = 0
    @State private var started = false
    @State private var finished = false
    @State private var totalPlanned = 0
    @State private var dragX: CGFloat = 0
    /// Ticks once a second so learning cards re-appear when their step is due.
    @State private var now = Date()
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private func card(_ hanzi: String) -> Card? {
        deck.cards.first { $0.hanzi == hanzi }
    }

    /// A card is ready when it's new/review, or its learning step is due.
    private func isReady(_ c: Card) -> Bool {
        switch c.state {
        case .new, .review: return true
        case .learning, .relearning: return c.due <= now
        }
    }

    /// First queued card that is ready now.
    private var current: Card? {
        for h in queue {
            if let c = card(h), isReady(c) { return c }
        }
        return nil
    }

    /// When the queue is non-empty but nothing is ready yet: the earliest due time.
    private var nextDue: Date? {
        queue.compactMap { card($0)?.due }.min()
    }

    private var progressFraction: Double {
        let total = max(reviewedCount + queue.count, 1)
        return Double(reviewedCount) / Double(total)
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            if finished || (started && queue.isEmpty) {
                SessionSummary(reviewed: reviewedCount, xp: progress.xp - startXP) { dismiss() }
            } else if let card = current {
                VStack(spacing: 0) {
                    topBar
                    cardView(card)
                }
            } else if started, !queue.isEmpty {
                waitingView
            } else {
                ProgressView().tint(Theme.textSecondary)
            }
        }
        .preferredColorScheme(.dark)
        .onReceive(ticker) { now = $0 }
        .onAppear {
            guard !started else { return }
            queue = deck.dueCards().map(\.hanzi)
            totalPlanned = queue.count
            startXP = progress.xp
            started = true
        }
    }

    // MARK: - Waiting for a learning step

    private var waitingView: some View {
        VStack(spacing: Theme.s4) {
            Image(systemName: "hourglass")
                .font(.system(size: 44))
                .foregroundStyle(Theme.gold)
            Text("Next card in \(countdownText)")
                .font(Theme.headline)
                .foregroundStyle(Theme.textPrimary)
                .monospacedDigit()
            Text("Short breaks between repeats help the word stick.")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
            Button("Finish for now") { finished = true }
                .buttonStyle(SecondaryButtonStyle())
                .padding(.top, Theme.s3)
        }
        .padding(Theme.s5)
    }

    private var countdownText: String {
        let secs = max(0, Int((nextDue ?? now).timeIntervalSince(now).rounded(.up)))
        return String(format: "%d:%02d", secs / 60, secs % 60)
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: Theme.s3) {
            Button {
                Haptics.tap()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Theme.surface))
            }
            .buttonStyle(PressableStyle())

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.surfaceHigh)
                    Capsule()
                        .fill(Theme.gradientAccent)
                        .frame(width: max(geo.size.width * progressFraction, 8))
                        .animation(.spring(duration: 0.5), value: progressFraction)
                }
            }
            .frame(height: 8)

            Text("\(queue.count)")
                .font(Theme.mono)
                .foregroundStyle(Theme.textSecondary)
                .frame(minWidth: 28, alignment: .trailing)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, Theme.s4)
        .padding(.top, Theme.s3)
    }

    // MARK: - Card

    @ViewBuilder
    private func cardView(_ card: Card) -> some View {
        VStack(spacing: Theme.s4) {
            Spacer(minLength: Theme.s3)

            flipCard(card)
                .padding(.horizontal, Theme.s4)
                .offset(x: dragX)
                .rotationEffect(.degrees(Double(dragX) / 24))
                .overlay(swipeTint)
                .gesture(
                    DragGesture(minimumDistance: 12)
                        .onChanged { value in
                            guard revealed else { return }
                            dragX = value.translation.width
                        }
                        .onEnded { value in
                            guard revealed else { return }
                            let w = value.translation.width
                            if w > 110 {
                                rate(card, .good)
                            } else if w < -110 {
                                rate(card, .again)
                            } else {
                                withAnimation(.spring(duration: 0.35)) { dragX = 0 }
                            }
                        }
                )
                .onTapGesture { reveal(card) }

            Text(revealed ? "Swipe left: Again   ·   Swipe right: Good" : "Tap the card to reveal")
                .font(Theme.caption)
                .foregroundStyle(Theme.textTertiary)

            Spacer(minLength: Theme.s3)

            if revealed {
                ratingButtons(card)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                Button { reveal(card) } label: {
                    Text("Show answer").frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, Theme.s4)
                .padding(.bottom, Theme.s4)
            }
        }
        .animation(.spring(duration: 0.4), value: revealed)
    }

    private func flipCard(_ card: Card) -> some View {
        ZStack {
            front(card)
                .opacity(revealed ? 0 : 1)
            back(card)
                .opacity(revealed ? 1 : 0)
                .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
        }
        .frame(maxWidth: .infinity, minHeight: 360)
        .padding(Theme.s5)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Theme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(Theme.stroke, lineWidth: 1)
                )
        )
        .rotation3DEffect(.degrees(revealed ? 180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
        .animation(.spring(duration: 0.55, bounce: 0.15), value: revealed)
    }

    private func front(_ card: Card) -> some View {
        VStack(spacing: Theme.s3) {
            Text(card.hanzi)
                .font(Theme.hanzi(88))
                .foregroundStyle(Theme.textPrimary)
                .minimumScaleFactor(0.4)
                .lineLimit(1)
            if card.state == .new {
                Text("NEW")
                    .font(.caption2.bold())
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Capsule().fill(Color.blue.opacity(0.2)))
                    .foregroundStyle(.blue)
            }
        }
    }

    private func back(_ card: Card) -> some View {
        VStack(spacing: Theme.s3) {
            Text(card.hanzi)
                .font(Theme.hanzi(52))
                .foregroundStyle(Theme.textPrimary)
                .minimumScaleFactor(0.4)
                .lineLimit(1)
            ToneText(pinyin: card.pinyin, size: 26)
            Text(card.english)
                .font(Theme.headline)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)

            Button {
                Haptics.select()
                Speaker.shared.speak(card.hanzi)
            } label: {
                Label("Listen", systemImage: "speaker.wave.2.fill")
            }
            .buttonStyle(SecondaryButtonStyle())

            if let ex = card.exampleZh {
                Rectangle().fill(Theme.stroke).frame(height: 1).padding(.vertical, 4)
                VStack(spacing: 4) {
                    Button {
                        Haptics.select()
                        Speaker.shared.speak(ex)
                    } label: {
                        Text(ex).font(Theme.hanzi(20)).foregroundStyle(Theme.textPrimary)
                    }
                    if let p = card.examplePinyin {
                        Text(p).font(Theme.caption).foregroundStyle(Theme.textSecondary)
                    }
                    if let e = card.exampleEn {
                        Text(e).font(Theme.caption).italic().foregroundStyle(Theme.textTertiary)
                    }
                }
                .multilineTextAlignment(.center)
            }
        }
    }

    private var swipeTint: some View {
        let strength = min(abs(Double(dragX)) / 160, 1)
        let tint: Color = dragX >= 0 ? .green : .red
        return RoundedRectangle(cornerRadius: 28, style: .continuous)
            .fill(tint.opacity(0.28 * strength))
            .padding(.horizontal, Theme.s4)
            .allowsHitTesting(false)
    }

    private func ratingButtons(_ card: Card) -> some View {
        HStack(spacing: Theme.s2) {
            ForEach(Rating.allCases, id: \.self) { r in
                Button { rate(card, r) } label: {
                    VStack(spacing: 2) {
                        Text(deck.intervalText(for: card, rating: r))
                            .font(Theme.caption)
                            .opacity(0.85)
                        Text(r.label)
                            .font(Theme.headline)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(color(for: r).gradient)
                    )
                }
                .buttonStyle(PressableStyle())
            }
        }
        .padding(.horizontal, Theme.s4)
        .padding(.bottom, Theme.s4)
    }

    // MARK: - Actions

    private func reveal(_ card: Card) {
        guard !revealed else { return }
        SoundHaptics.shared.play(.cardFlip)
        revealed = true
        Speaker.shared.speak(card.hanzi)
    }

    private func rate(_ card: Card, _ rating: Rating) {
        // Ignore stray double-taps: only a revealed card that is still queued can be rated.
        guard revealed, queue.contains(card.hanzi) else { return }
        let wasNew = card.state == .new
        deck.review(card.hanzi, rating: rating)
        incentives.record(.cardReviewed(hanzi: card.hanzi, rating: rating.rawValue, wasNew: wasNew))
        progress.award(.cardReviewed(rating))
        progress.checkAchievements(deck: deck)
        reviewedCount += 1
        switch rating {
        case .again: SoundHaptics.shared.play(.wrong)
        case .hard: Haptics.tap()
        case .good, .easy: SoundHaptics.shared.play(.correct)
        }
        queue.removeAll { $0 == card.hanzi }
        // Requeue cards that are still due within this session (learning steps).
        if let updated = deck.cards.first(where: { $0.hanzi == card.hanzi }),
           updated.state == .learning || updated.state == .relearning,
           updated.due.timeIntervalSinceNow < 20 * 60 {
            queue.append(updated.hanzi)
        }
        // Reset the next card instantly (no flip-back or swipe animation).
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) {
            revealed = false
            dragX = 0
        }
        now = Date()
        if queue.isEmpty { finished = true }
    }

    private func color(for r: Rating) -> Color {
        switch r {
        case .again: .red
        case .hard: .orange
        case .good: .green
        case .easy: .blue
        }
    }
}

private struct SessionSummary: View {
    let reviewed: Int
    let xp: Int
    let onDone: () -> Void
    @State private var burst = false

    var body: some View {
        ZStack {
            Confetti(active: burst)
            VStack(spacing: Theme.s4) {
                ZStack {
                    Circle()
                        .fill(Theme.gradientAccent)
                        .frame(width: 120, height: 120)
                        .shadow(color: Theme.accent.opacity(0.5), radius: 24)
                    Image(systemName: "checkmark")
                        .font(.system(size: 54, weight: .bold))
                        .foregroundStyle(.white)
                }
                .scaleEffect(burst ? 1 : 0.3)

                Text("Session complete")
                    .font(Theme.title)
                    .foregroundStyle(Theme.textPrimary)

                HStack(spacing: Theme.s3) {
                    summaryTile("\(reviewed)", "cards", Theme.textPrimary)
                    summaryTile("+\(max(xp, 0))", "XP", Theme.gold)
                }
                .padding(.horizontal, Theme.s5)

                Button("Done", action: onDone)
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.horizontal, Theme.s5)
                    .padding(.top, Theme.s3)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.55)) { burst = true }
            Haptics.success()
        }
    }

    private func summaryTile(_ value: String, _ label: String, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundStyle(color)
            Text(label).font(Theme.caption).foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.s4)
        .cardStyle()
    }
}

/// Simple falling confetti.
private struct Confetti: View {
    let active: Bool

    private struct Piece {
        let x: CGFloat, delay: Double, color: Color, size: CGFloat, spin: Double
    }

    /// Generated once per Confetti instance (@State), so re-renders don't re-randomise it.
    @State private var pieces: [Piece] = (0..<40).map { _ in
        Piece(x: CGFloat.random(in: 0...1), delay: Double.random(in: 0...0.6),
              color: [Color.red, .orange, .yellow, .green, .blue, .pink, .purple].randomElement()!,
              size: CGFloat.random(in: 6...12), spin: Double.random(in: 180...720))
    }

    var body: some View {
        GeometryReader { geo in
            ForEach(pieces.indices, id: \.self) { i in
                let p = pieces[i]
                RoundedRectangle(cornerRadius: 2)
                    .fill(p.color)
                    .frame(width: p.size, height: p.size * 1.6)
                    .rotationEffect(.degrees(active ? p.spin : 0))
                    .position(x: p.x * geo.size.width, y: active ? geo.size.height + 40 : -40)
                    .animation(.easeIn(duration: 2.2).delay(p.delay), value: active)
            }
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }
}
