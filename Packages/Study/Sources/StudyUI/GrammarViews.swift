#if canImport(SwiftUI)
import SwiftUI
import StudyCore

/// List of grammar lessons in order.
public struct GrammarListView: View {
    @ObservedObject var store: StudyStore

    public init(store: StudyStore) { self.store = store }

    public var body: some View {
        List {
            ForEach(store.library.lessons) { lesson in
                NavigationLink {
                    GrammarLessonView(store: store, lesson: lesson)
                } label: {
                    HStack(spacing: 12) {
                        Text("\(lesson.order)")
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(StudyTheme.grammar))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(lesson.title).font(.headline).foregroundStyle(StudyTheme.textPrimary)
                            Text(lesson.summary).font(.caption).foregroundStyle(StudyTheme.textSecondary).lineLimit(2)
                        }
                        Spacer(minLength: 0)
                        if let best = store.bestScore(lesson) {
                            Chip(text: "\(best)/\(lesson.quiz.count)",
                                 color: best == lesson.quiz.count ? StudyTheme.correct : StudyTheme.textSecondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .listRowBackground(StudyTheme.surface)
        }
        .studyScreen("Grammar")
    }
}

/// Pattern, rule, colour-coded examples and a short quiz.
public struct GrammarLessonView: View {
    @ObservedObject var store: StudyStore
    let lesson: GrammarLesson

    public init(store: StudyStore, lesson: GrammarLesson) {
        self.store = store
        self.lesson = lesson
    }

    private var usedRoles: [SentencePart.Role] {
        let used = Set(lesson.examples.flatMap { $0.parts.map(\.role) })
        return SentencePart.Role.allCases.filter { used.contains($0) && $0 != .other }
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Pattern header
                VStack(alignment: .leading, spacing: 8) {
                    Text(lesson.title).font(.title3.weight(.bold)).foregroundStyle(StudyTheme.textPrimary)
                    Text(lesson.pattern)
                        .font(.system(.title2, design: .rounded).weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(StudyTheme.grammar))
                }

                // Rule
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(lesson.ruleParagraphs.enumerated()), id: \.offset) { _, para in
                        Text(para).font(.body).foregroundStyle(StudyTheme.textPrimary.opacity(0.9))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(16)
                .studyCard()

                // Legend
                if !usedRoles.isEmpty {
                    FlowLegend(roles: usedRoles)
                }

                // Examples
                Text("Examples").font(.headline).foregroundStyle(StudyTheme.textSecondary)
                ForEach(Array(lesson.examples.enumerated()), id: \.offset) { _, ex in
                    Button { StudySpeaker.shared.speak(ex.hanzi) } label: {
                        HStack(alignment: .top, spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                coloured(ex).font(.system(size: 26, weight: .medium, design: .serif))
                                Text(ex.pinyin).font(.subheadline).foregroundStyle(StudyTheme.textSecondary)
                                Text(ex.english).font(.subheadline.italic()).foregroundStyle(StudyTheme.textSecondary)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "speaker.wave.2.fill").foregroundStyle(StudyTheme.accent)
                        }
                        .padding(14)
                        .studyCard()
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                // Quiz
                if !lesson.quiz.isEmpty {
                    Text("Quick check").font(.headline).foregroundStyle(StudyTheme.textSecondary)
                    GrammarQuizView(questions: lesson.quiz, bestScore: store.bestScore(lesson)) { score in
                        store.recordQuiz(lesson, score: score)
                    }
                }
            }
            .padding(16)
        }
        .studyScreen("Lesson \(lesson.order)")
    }

    /// Colour-coded sentence built by Text concatenation.
    private func coloured(_ ex: GrammarExample) -> Text {
        ex.parts.reduce(Text("")) { acc, part in
            acc + Text(part.text).foregroundColor(StudyTheme.color(part.role))
        }
    }
}

/// Wrapping legend of role colour dots.
struct FlowLegend: View {
    let roles: [SentencePart.Role]
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), alignment: .leading)], alignment: .leading, spacing: 8) {
            ForEach(roles, id: \.self) { role in
                HStack(spacing: 6) {
                    Circle().fill(StudyTheme.color(role)).frame(width: 10, height: 10)
                    Text(role.label).font(.caption.weight(.medium)).foregroundStyle(StudyTheme.textSecondary)
                }
            }
        }
    }
}

/// Sequential multiple-choice quiz with per-question feedback.
struct GrammarQuizView: View {
    let questions: [QuizQuestion]
    let bestScore: Int?
    let onFinish: (Int) -> Bool   // returns true if new best

    @State private var index = 0
    @State private var picked: Int?
    @State private var score = 0
    @State private var finished = false
    @State private var newBest = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if finished {
                VStack(alignment: .leading, spacing: 8) {
                    Text("You scored \(score)/\(questions.count)")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(score == questions.count ? StudyTheme.correct : StudyTheme.textPrimary)
                    if newBest { Text("New best!").font(.subheadline).foregroundStyle(StudyTheme.correct) }
                    else if let bestScore { Text("Best: \(max(bestScore, score))/\(questions.count)").font(.subheadline).foregroundStyle(StudyTheme.textSecondary) }
                    Button("Try again") { reset() }.buttonStyle(.borderedProminent).tint(StudyTheme.accent)
                }
            } else {
                let q = questions[index]
                Text("Question \(index + 1) of \(questions.count)").font(.caption).foregroundStyle(StudyTheme.textSecondary)
                Text(q.prompt).font(.headline).foregroundStyle(StudyTheme.textPrimary)
                ForEach(Array(q.choices.enumerated()), id: \.offset) { i, choice in
                    Button {
                        guard picked == nil else { return }
                        withAnimation(StudyTheme.spring) {
                            picked = i
                            if q.isCorrect(i) { score += 1 }
                        }
                    } label: {
                        HStack {
                            Text(choice).foregroundStyle(StudyTheme.textPrimary).multilineTextAlignment(.leading)
                            Spacer()
                            if let picked {
                                if i == q.answer { Image(systemName: "checkmark.circle.fill").foregroundStyle(StudyTheme.correct) }
                                else if i == picked { Image(systemName: "xmark.circle.fill").foregroundStyle(StudyTheme.wrong) }
                            }
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(fill(for: i, q)))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(StudyTheme.surfaceStroke))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                if let picked {
                    Text((q.isCorrect(picked) ? "Correct. " : "Not quite. ") + q.explanation)
                        .font(.subheadline)
                        .foregroundStyle(q.isCorrect(picked) ? StudyTheme.correct : StudyTheme.wrong)
                    Button(index + 1 < questions.count ? "Next" : "See score") { advance() }
                        .buttonStyle(.borderedProminent).tint(StudyTheme.accent)
                }
            }
        }
        .padding(16)
        .studyCard()
    }

    private func fill(for i: Int, _ q: QuizQuestion) -> Color {
        guard let picked else { return StudyTheme.surface }
        if i == q.answer { return StudyTheme.correct.opacity(0.18) }
        if i == picked { return StudyTheme.wrong.opacity(0.18) }
        return StudyTheme.surface
    }

    private func advance() {
        withAnimation(StudyTheme.spring) {
            picked = nil
            if index + 1 < questions.count { index += 1 }
            else { finished = true; newBest = onFinish(score) }
        }
    }

    private func reset() {
        withAnimation(StudyTheme.spring) { index = 0; picked = nil; score = 0; finished = false; newBest = false }
    }
}
#endif
