import SwiftUI

/// Former "Learn" tab (retired; lessons now live at the top of the Study tab via StudyStartHereSection).
struct LearnView: View {
    init() {}

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.s4) {
                    Text("Start here")
                        .font(Theme.title)
                        .foregroundStyle(Theme.textPrimary)
                    Text("Three short things that make the reels much easier to follow.")
                        .font(Theme.body)
                        .foregroundStyle(Theme.textSecondary)

                    NavigationLink { TonesLessonView() } label: {
                        LessonRow(symbol: "waveform", title: "Pinyin & tones",
                                  subtitle: "The 4 tones plus neutral, with a listening quiz")
                    }
                    NavigationLink { FirstWordsView() } label: {
                        LessonRow(symbol: "textformat.abc", title: "First 50 words",
                                  subtitle: "The most useful beginner words. Tap to hear, add to cards")
                    }
                    NavigationLink { TipsView() } label: {
                        LessonRow(symbol: "lightbulb", title: "How to use this app",
                                  subtitle: "Reels, tapping words, and your daily review")
                    }
                }
                .padding(Theme.s4)
            }
            .screenBackground()
            .navigationTitle("Learn")
            .navigationBarTitleDisplayMode(.inline)
        }
        .buttonStyle(PressableStyle())
    }
}

struct LessonRow: View {
    let symbol: String
    let title: String
    let subtitle: String
    /// false = flat row (used inside the Study tab's List, which supplies its own row chrome).
    var card: Bool = true

    var body: some View {
        HStack(spacing: Theme.s3) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(Theme.accent)
                .frame(width: 44, height: 44)
                .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.headline).foregroundStyle(Theme.textPrimary)
                Text(subtitle).font(Theme.caption).foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.leading)
            }
            Spacer()
            if card { Image(systemName: "chevron.right").foregroundStyle(Theme.textTertiary) }
        }
        .contentShape(Rectangle())
        .modifier(LessonRowChrome(card: card))
    }
}

private struct LessonRowChrome: ViewModifier {
    let card: Bool
    func body(content: Content) -> some View {
        if card {
            content.padding(Theme.s4).cardStyle()
        } else {
            content.padding(.vertical, Theme.s2)
        }
    }
}
