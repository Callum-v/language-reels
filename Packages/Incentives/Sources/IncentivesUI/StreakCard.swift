import SwiftUI
import IncentivesCore

struct StreakCard: View {
    @Environment(IncentivesStore.self) private var store

    var body: some View {
        let engine = store.engine
        let now = store.now
        let streak = store.state.streak
        let active = engine.isStreakActiveToday(now: now)
        let week = engine.recentDays(7, now: now)
        IncentiveCard(title: "Streak", symbol: "flame.fill", tint: .orange) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(streak.current)")
                    .font(.system(size: 48, weight: .heavy, design: .rounded))
                    .foregroundStyle(active ? Color.orange.gradient : Color.gray.gradient)
                Text(streak.current == 1 ? "day" : "days").font(.title3).foregroundStyle(.secondary)
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    HStack(spacing: 2) {
                        ForEach(0..<store.config.maxFreezes, id: \.self) { i in
                            Image(systemName: "snowflake")
                                .foregroundStyle(i < streak.freezes ? Color.cyan : Color.gray.opacity(0.3))
                        }
                    }
                    Text("Best: \(streak.longest)").font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 0) {
                ForEach(week.indices, id: \.self) { i in
                    let item = week[i]
                    let isToday = item.day == Day(now, calendar: engine.calendar)
                    let done = item.record.xp >= store.config.streakMinXP
                    VStack(spacing: 4) {
                        Text(weekdayLetter(item.day, engine.calendar)).font(.caption2).foregroundStyle(.secondary)
                        ZStack {
                            Circle()
                                .fill(done ? Color.orange : (item.record.frozen ? Color.cyan.opacity(0.25) : Color.gray.opacity(0.15)))
                                .frame(width: 28, height: 28)
                            if done {
                                Image(systemName: "flame.fill").font(.caption).foregroundStyle(.white)
                            } else if item.record.frozen {
                                Image(systemName: "snowflake").font(.caption).foregroundStyle(.cyan)
                            }
                        }
                        .overlay(Circle().stroke(isToday ? Color.orange : .clear, lineWidth: 2).frame(width: 32, height: 32))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            Text(statusLine(active: active, engine: engine, now: now))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private func weekdayLetter(_ day: Day, _ cal: Calendar) -> String {
        let idx = cal.component(.weekday, from: day.date(calendar: cal)) - 1
        return cal.veryShortWeekdaySymbols[idx]
    }

    private func statusLine(active: Bool, engine: IncentivesEngine, now: Date) -> String {
        if active { return "Today counts. See you tomorrow!" }
        let need = engine.xpNeededForStreakToday(now: now)
        if store.state.streak.current > 0 { return "Earn \(need) more XP today to keep your streak." }
        return "Earn \(need) XP today to start a streak. One reel will do."
    }
}

#Preview {
    StreakCard().environment(IncentivesStore.preview()).padding()
}
