#if canImport(SwiftUI)
import SwiftUI
import StudyCore

/// Tier picker, overall progress and the list of daily batches.
public struct WordTierView: View {
    @ObservedObject var store: StudyStore
    @State private var tier: WordTier

    public init(store: StudyStore, initialTier: WordTier = .first100) {
        self.store = store
        _tier = State(initialValue: initialTier)
    }

    public var body: some View {
        let batches = store.batches(for: tier)
        let next = store.nextBatch(for: tier)
        List {
            Section {
                header
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))

            if batches.isEmpty {
                Section {
                    StudyEmptyState(symbol: "character.book.closed",
                                    title: "No words yet",
                                    message: "This word list is empty. Update the app to get the latest content.")
                }
                .listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(batches) { batch in
                        NavigationLink {
                            BatchView(store: store, batch: batch)
                        } label: {
                            batchRow(batch, isNext: batch.index == next?.index)
                        }
                    }
                } header: {
                    Text(verbatim: "DAILY BATCHES · 10 WORDS A DAY")
                        .font(.system(.caption, design: .rounded, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(StudyTheme.textTertiary)
                }
                .studyRow()
            }
        }
        .studyScreen(tier.title)
    }

    private var header: some View {
        let total = store.library.words(for: tier).count
        let learned = store.learnedCount(for: tier)
        let fraction = store.fraction(for: tier)
        return VStack(alignment: .leading, spacing: StudyTheme.s4) {
            Picker("Tier", selection: $tier) {
                ForEach(WordTier.allCases) { t in
                    Text(verbatim: "\(t.rankLimit)").tag(t)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            HStack(spacing: StudyTheme.s4) {
                StudyProgressRing(value: fraction, tint: fraction >= 1 ? StudyTheme.correct : StudyTheme.accent, lineWidth: 7)
                    .frame(width: 68, height: 68)
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(learned) of \(total)")
                        .font(StudyTheme.title)
                        .foregroundStyle(StudyTheme.textPrimary)
                        .monospacedDigit()
                    Text("words learned in the \(tier.title.lowercased())")
                        .font(StudyTheme.caption)
                        .foregroundStyle(StudyTheme.textSecondary)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(StudyTheme.s4)
        .studyCard()
    }

    private func batchRow(_ batch: WordBatch, isNext: Bool) -> some View {
        let done = store.isComplete(batch)
        let learned = store.learnedCount(in: batch)
        let fraction = batch.words.isEmpty ? 0 : Double(learned) / Double(batch.words.count)
        let preview = batch.words.prefix(5).map(\.hanzi).joined(separator: " ") + (batch.words.count > 5 ? " …" : "")
        let range: String = {
            guard let first = batch.words.first, let last = batch.words.last else { return "" }
            return "#\(first.rank)–\(last.rank)"
        }()
        return HStack(spacing: StudyTheme.s3) {
            ZStack {
                StudyProgressRing(value: done ? 1 : fraction,
                                  tint: done ? StudyTheme.correct : StudyTheme.accent,
                                  lineWidth: 3.5, showsPercent: false)
                if done {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(StudyTheme.correct)
                } else {
                    Text(verbatim: "\(batch.index)")
                        .font(.system(size: 13, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(isNext ? StudyTheme.accent : StudyTheme.textSecondary)
                }
            }
            .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text("Day \(batch.index)")
                        .font(StudyTheme.headline)
                        .foregroundStyle(StudyTheme.textPrimary)
                    if isNext && !done {
                        Chip(text: "UP NEXT", color: StudyTheme.accent)
                    }
                }
                Text(verbatim: preview)
                    .font(.system(size: 17, weight: .medium, design: .rounded))
                    .foregroundStyle(StudyTheme.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Text(verbatim: range)
                .font(.caption.monospacedDigit())
                .foregroundStyle(StudyTheme.textTertiary)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(verbatim: done ? "Learned" : "\(learned) of \(batch.words.count) learned"))
    }
}
#endif
