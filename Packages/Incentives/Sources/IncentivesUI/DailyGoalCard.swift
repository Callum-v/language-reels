import SwiftUI
import IncentivesCore

struct DailyGoalCard: View {
    @Environment(IncentivesStore.self) private var store
    @State private var showPicker = false

    var body: some View {
        let today = store.engine.today(now: store.now)
        let goal = store.state.dailyGoalXP
        let fraction = store.engine.goalFraction(now: store.now)
        IncentiveCard(title: "Daily goal", symbol: "target", tint: .teal) {
            HStack(spacing: 20) {
                ZStack {
                    Circle().stroke(Color.teal.opacity(0.15), lineWidth: 12)
                    Circle()
                        .trim(from: 0, to: fraction)
                        .stroke(Color.teal.gradient, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.spring, value: fraction)
                    if today.goalMet {
                        Image(systemName: "checkmark").font(.title.bold()).foregroundStyle(.teal)
                    } else {
                        Text("\(Int(fraction * 100))%").font(.headline.monospacedDigit())
                    }
                }
                .frame(width: 84, height: 84)

                VStack(alignment: .leading, spacing: 6) {
                    Text("\(today.xp) / \(goal) XP").font(.title3.bold().monospacedDigit())
                    Text(today.goalMet ? "Goal done. 太棒了!" : "\(max(0, goal - today.xp)) XP to go")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Button("Change goal") { showPicker = true }
                        .font(.subheadline)
                        .tint(.teal)
                }
                Spacer(minLength: 0)
            }
        }
        .sheet(isPresented: $showPicker) {
            GoalPickerView().presentationDetents([.medium])
        }
    }
}

struct GoalPickerView: View {
    @Environment(IncentivesStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(store.config.goalOptions) { option in
                Button {
                    store.setDailyGoal(xp: option.xp)
                    dismiss()
                } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(option.name).font(.headline)
                            Text("\(option.xp) XP a day · about \(option.xp / 5) reviews").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if option.xp == store.state.dailyGoalXP {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(.teal)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .navigationTitle("Daily goal")
            .incentivesInlineTitle()
        }
    }
}

#Preview {
    DailyGoalCard().environment(IncentivesStore.preview()).padding()
}
