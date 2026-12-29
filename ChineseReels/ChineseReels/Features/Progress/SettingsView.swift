import SwiftUI
import IncentivesUI

struct SettingsView: View {
    @Environment(IncentivesStore.self) private var incentives
    @Environment(ProgressStore.self) private var legacyProgress
    @Environment(DeckStore.self) private var deck
    @Environment(ClipLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var confirmReset = false
    @AppStorage(ReelLevel.key) private var level = 0
    @State private var viewing = ViewingStats(Persistence.load([ViewingStats.Watch].self, from: ViewingStats.file) ?? [])

    private var goalBinding: Binding<Int> {
        Binding(get: { incentives.state.dailyGoalXP },
                set: { incentives.setDailyGoal(xp: $0) })
    }

    /// Always includes the current goal, even if it isn't one of the presets.
    private var goalOptions: [Int] {
        Array(Set([20, 30, 50, 100, 150, 200, incentives.state.dailyGoalXP])).sorted()
    }

    var body: some View {
        @Bindable var deck = deck
        @Bindable var library = library

        NavigationStack {
            Form {
                Section("Goals") {
                    Picker("Daily XP goal", selection: goalBinding) {
                        ForEach(goalOptions, id: \.self) { Text("\($0) XP").tag($0) }
                    }
                    Stepper("New cards per day: \(deck.newPerDay)", value: $deck.newPerDay, in: 0...100, step: 5)
                }

                Section {
                    Picker("Your Chinese", selection: $level) {
                        Text("Total beginner").tag(0)
                        Text("A few words").tag(1)
                        Text("Can read pinyin").tag(2)
                        Text("Can hold a basic chat").tag(3)
                    }
                } footer: {
                    Text("Reels are picked with speech at the right speed for you. It goes up by itself as you learn more HSK words.")
                }

                Section {
                    LabeledContent("Visits", value: "\(viewing.visits)")
                    if viewing.visits > 0 {
                        LabeledContent("Reels a visit", value: String(format: "%.0f", Double(viewing.reels) / Double(viewing.visits)))
                        LabeledContent("Minutes a visit", value: String(format: "%.1f", viewing.minutes / Double(viewing.visits)))
                        LabeledContent("Skipped", value: "\(100 * viewing.skipped / viewing.reels)%")
                    }
                    if viewing.days > 0 { LabeledContent("Back the next day", value: "\(100 * viewing.cameBack / viewing.days)%") }
                } header: {
                    Text("Your viewing")
                } footer: {
                    Text("Counted on this phone and sent nowhere.")
                }

                Section {
                    TextField("https://…/manifest.json", text: $library.manifestURLString)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button {
                        Task { await library.load() }
                    } label: {
                        HStack {
                            Text("Reload clips")
                            Spacer()
                            if library.isLoading { ProgressView() }
                        }
                    }
                    .disabled(library.isLoading)
                    if let err = library.errorMessage {
                        Text(err).font(.caption).foregroundStyle(.red)
                    }
                    Text("\(library.clips.count) clips loaded").font(.caption).foregroundStyle(.secondary)
                } header: {
                    Text("Clip source")
                } footer: {
                    Text("Leave empty to use only the clips bundled with the app.")
                }

                Section {
                    Button("Reset progress", role: .destructive) { confirmReset = true }
                } footer: {
                    Text("Clears XP, streaks, watched reels and achievements. Your flashcards are kept.")
                }
                SoundSettingsRow()

                Section("About") {
                    Text("Stroke data: Make Me a Hanzi (Arphic Public License). Dictionary: CC-CEDICT (CC BY-SA 4.0).")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .confirmationDialog("Reset all progress?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Reset progress", role: .destructive) {
                    incentives.resetProgress()
                    legacyProgress.reset()
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }
}
