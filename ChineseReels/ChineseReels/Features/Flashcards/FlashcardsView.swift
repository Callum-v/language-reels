import SwiftUI

struct FlashcardsView: View {
    @Environment(DeckStore.self) private var deck
    @Environment(\.scenePhase) private var scenePhase
    @State private var reviewing = false
    @State private var refreshID = UUID()

    private var newCount: Int { deck.cards.filter { $0.state == .new }.count }
    private var learningCount: Int { deck.cards.filter { $0.state == .learning || $0.state == .relearning }.count }

    var body: some View {
        NavigationStack {
            Group {
                if deck.cards.isEmpty {
                    EmptyStateView(
                        symbol: "rectangle.stack.badge.plus",
                        title: "No cards yet",
                        message: "Open the Reels tab, tap any word in the subtitles, then tap “Add to flashcards”."
                    )
                } else {
                    // Re-evaluate due counts every 30s (and on return to foreground) so they never go stale.
                    TimelineView(.periodic(from: .now, by: 30)) { _ in
                        overview
                    }
                    .id(refreshID)
                }
            }
            .screenBackground()
            .navigationTitle("Flashcards")
            .toolbarColorScheme(.dark, for: .navigationBar)
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { refreshID = UUID() }
            }
            .fullScreenCover(isPresented: $reviewing, onDismiss: { refreshID = UUID() }) {
                ReviewSessionView()
            }
        }
    }

    private var overview: some View {
        ScrollView {
            VStack(spacing: Theme.s5) {
                dueRing

                HStack(spacing: Theme.s3) {
                    statTile("\(newCount)", "New", .blue)
                    statTile("\(learningCount)", "Learning", .orange)
                    statTile("\(deck.knownCount)", "Known", .green)
                }

                Button {
                    Haptics.tap()
                    reviewing = true
                } label: {
                    Label(deck.dueCount > 0 ? "Start review" : "All caught up",
                          systemImage: deck.dueCount > 0 ? "play.fill" : "checkmark.seal.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(deck.dueCount == 0)
                .opacity(deck.dueCount == 0 ? 0.5 : 1)

                NavigationLink {
                    CardListView()
                } label: {
                    HStack {
                        Label("All cards", systemImage: "list.bullet")
                            .foregroundStyle(Theme.textPrimary)
                        Spacer()
                        Text("\(deck.cards.count)").foregroundStyle(Theme.textSecondary)
                        Image(systemName: "chevron.right")
                            .font(.footnote.bold())
                            .foregroundStyle(Theme.textTertiary)
                    }
                    .padding(Theme.s4)
                    .cardStyle()
                }
                .buttonStyle(PressableStyle())

                HStack {
                    Text("New cards per day").foregroundStyle(Theme.textSecondary)
                    Spacer()
                    Text("\(deck.newPerDay)").foregroundStyle(Theme.textPrimary)
                }
                .font(Theme.body)
                .padding(.horizontal, Theme.s2)
            }
            .padding(Theme.s4)
        }
    }

    private var dueRing: some View {
        let done = deck.reviewsOn(day: .now)
        let total = done + deck.dueCount
        let fraction = total == 0 ? 1.0 : Double(done) / Double(total)
        return ZStack {
            Circle().stroke(Theme.surfaceHigh, lineWidth: 16)
            Circle()
                .trim(from: 0, to: max(fraction, 0.001))
                .stroke(Theme.gradientAccent, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.8), value: fraction)
            VStack(spacing: 2) {
                Text("\(deck.dueCount)")
                    .font(.system(size: 64, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                    .contentTransition(.numericText())
                Text("due now").font(Theme.caption).foregroundStyle(Theme.textSecondary)
                Text("\(done) reviewed today").font(Theme.caption).foregroundStyle(Theme.textTertiary)
            }
        }
        .frame(width: 220, height: 220)
        .padding(.top, Theme.s3)
    }

    private func statTile(_ value: String, _ label: String, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(color)
            Text(label).font(Theme.caption).foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.s4)
        .cardStyle()
    }
}
