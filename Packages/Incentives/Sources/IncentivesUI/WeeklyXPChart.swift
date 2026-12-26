import SwiftUI
import Charts
import IncentivesCore

/// XP per day for the last 7 days, with the daily goal as a dashed line.
public struct WeeklyXPChart: View {
    @Environment(IncentivesStore.self) private var store
    public init() {}

    private struct Bar: Identifiable {
        let id: String
        let label: String
        let xp: Int
        let goalMet: Bool
    }

    public var body: some View {
        let cal = store.engine.calendar
        let bars = store.engine.recentDays(7, now: store.now).enumerated().map { (i, item) -> Bar in
            Bar(id: item.day.description,
                label: i == 6 ? "Today" : cal.shortWeekdaySymbols[cal.component(.weekday, from: item.day.date(calendar: cal)) - 1],
                xp: item.record.xp,
                goalMet: item.record.goalMet)
        }
        let total = bars.reduce(0) { $0 + $1.xp }
        IncentiveCard(title: "This week", symbol: "chart.bar.fill", tint: .indigo) {
            Text("\(total) XP in the last 7 days").font(.subheadline).foregroundStyle(.secondary)
            Chart {
                ForEach(bars) { bar in
                    BarMark(x: .value("Day", bar.label), y: .value("XP", bar.xp))
                        .foregroundStyle(bar.goalMet ? Color.teal.gradient : Color.indigo.opacity(0.6).gradient)
                        .cornerRadius(6)
                }
                RuleMark(y: .value("Goal", store.state.dailyGoalXP))
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    .foregroundStyle(.teal)
                    .annotation(position: .top, alignment: .leading) {
                        Text("Goal").font(.caption2).foregroundStyle(.teal)
                    }
            }
            .chartXScale(domain: bars.map(\.label))
            .frame(height: 160)
        }
    }
}

#Preview {
    WeeklyXPChart().environment(IncentivesStore.preview()).padding()
}
