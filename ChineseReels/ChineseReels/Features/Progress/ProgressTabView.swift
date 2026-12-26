import SwiftUI

struct ProgressTabView: View {
    @Environment(ProgressStore.self) private var progress
    @Environment(DeckStore.self) private var deck
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    HStack(spacing: 12) {
                        StatTile(value: "\(progress.currentStreak)", label: "Day streak",
                                 symbol: "flame.fill", tint: .orange)
                        StatTile(value: "\(deck.knownCount)", label: "Words known",
                                 symbol: "brain.head.profile", tint: .purple)
                        StatTile(value: "\(deck.cards.count)", label: "Cards",
                                 symbol: "rectangle.stack.fill", tint: .blue)
                    }

                    levelCard
                    goalCard
                    heatmapCard
                    achievementsCard
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Progress")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .onAppear { progress.checkAchievements(deck: deck) }
        }
    }

    private var levelCard: some View {
        SectionCard {
            HStack {
                Text("Level \(progress.level)").font(.title2.bold())
                Spacer()
                Text("\(progress.xp) XP total").foregroundStyle(.secondary).font(.subheadline)
            }
            ProgressView(value: Double(progress.xpIntoLevel), total: Double(progress.xpForNextLevel))
                .tint(.accentColor)
            Text("\(progress.xpForNextLevel - progress.xpIntoLevel) XP to level \(progress.level + 1)")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var goalCard: some View {
        SectionCard {
            HStack(spacing: 20) {
                ZStack {
                    Circle().stroke(Color.accentColor.opacity(0.15), lineWidth: 12)
                    Circle()
                        .trim(from: 0, to: progress.dailyGoalProgress)
                        .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.easeOut, value: progress.dailyGoalProgress)
                    if progress.dailyGoalProgress >= 1 {
                        Image(systemName: "checkmark").font(.title2.bold()).foregroundStyle(Color.accentColor)
                    } else {
                        Text("\(Int(progress.dailyGoalProgress * 100))%").font(.headline)
                    }
                }
                .frame(width: 80, height: 80)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Daily goal").font(.headline)
                    Text("\(progress.todayXP) / \(progress.dailyGoalXP) XP today")
                        .foregroundStyle(.secondary)
                    Text("Best streak: \(max(progress.longestStreak, progress.currentStreak)) days")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }
        }
    }

    private var heatmapCard: some View {
        SectionCard {
            Text("Last 12 weeks").font(.headline)
            ActivityHeatmap(xpByDay: progress.xpByDay, goal: progress.dailyGoalXP)
        }
    }

    private var achievementsCard: some View {
        SectionCard {
            HStack {
                Text("Achievements").font(.headline)
                Spacer()
                Text("\(progress.unlocked.count)/\(ProgressStore.allAchievements.count)")
                    .foregroundStyle(.secondary).font(.subheadline)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 14) {
                ForEach(ProgressStore.allAchievements) { a in
                    let on = progress.unlocked.contains(a.id)
                    VStack(spacing: 6) {
                        Image(systemName: a.symbol)
                            .font(.title2)
                            .frame(width: 48, height: 48)
                            .background(Circle().fill(on ? Color.accentColor.opacity(0.18) : Color.gray.opacity(0.12)))
                            .foregroundStyle(on ? Color.accentColor : .gray)
                        Text(a.title).font(.caption.bold()).multilineTextAlignment(.center)
                        Text(a.detail).font(.caption2).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center).lineLimit(2)
                    }
                    .opacity(on ? 1 : 0.55)
                }
            }
        }
    }
}

private struct SectionCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color(.secondarySystemGroupedBackground)))
    }
}

private struct StatTile: View {
    let value: String
    let label: String
    let symbol: String
    let tint: Color
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).font(.title2).foregroundStyle(tint)
            Text(value).font(.title.bold()).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color(.secondarySystemGroupedBackground)))
    }
}

struct ActivityHeatmap: View {
    let xpByDay: [String: Int]
    let goal: Int
    private let weeks = 12

    /// Columns are weeks (oldest → newest), rows are weekdays.
    private var grid: [[Date?]] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        let weekday = cal.component(.weekday, from: today) - cal.firstWeekday
        let offset = (weekday + 7) % 7
        let startOfThisWeek = cal.date(byAdding: .day, value: -offset, to: today)!
        let firstDay = cal.date(byAdding: .day, value: -7 * (weeks - 1), to: startOfThisWeek)!
        return (0..<weeks).map { w in
            (0..<7).map { d in
                let date = cal.date(byAdding: .day, value: w * 7 + d, to: firstDay)!
                return date > today ? nil : date
            }
        }
    }

    private func color(for date: Date?) -> Color {
        guard let date else { return .clear }
        let xp = xpByDay[ProgressStore.key(for: date)] ?? 0
        if xp == 0 { return Color.gray.opacity(0.15) }
        let ratio = min(1, Double(xp) / Double(max(goal, 1)))
        return Color.accentColor.opacity(0.3 + 0.7 * ratio)
    }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(grid.enumerated()), id: \.offset) { _, week in
                VStack(spacing: 4) {
                    ForEach(Array(week.enumerated()), id: \.offset) { _, day in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(color(for: day))
                            .aspectRatio(1, contentMode: .fit)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }
}
