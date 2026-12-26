import SwiftUI

/// "Start here" block shown at the top of the Study tab (replaces the old Learn tab).
/// Rendered inside StudyHomeView's NavigationStack, so it must not create its own.
struct StudyStartHereSection: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s2) {
            Text("Start here")
                .font(Theme.headline)
                .foregroundStyle(Theme.textPrimary)
            Text("Short lessons and practice that make the reels much easier to follow.")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
                .padding(.bottom, Theme.s1)

            NavigationLink { TonesLessonView() } label: {
                LessonRow(symbol: "waveform", title: "Pinyin & tones",
                          subtitle: "The 4 tones plus neutral, with a listening quiz", card: false)
            }
            Divider()
            NavigationLink { FirstWordsView() } label: {
                LessonRow(symbol: "textformat.abc", title: "First 50 words",
                          subtitle: "The most useful beginner words. Tap to hear, add to cards", card: false)
            }
            Divider()
            NavigationLink { TipsView() } label: {
                LessonRow(symbol: "lightbulb", title: "How to use this app",
                          subtitle: "Reels, tapping words, and your daily review", card: false)
            }
            #if canImport(PracticeUI)
            Divider()
            PracticeLinkRow()
            #endif
        }
        .padding(.vertical, Theme.s2)
        // Explicit button style keeps each link independently tappable inside one List row.
        .buttonStyle(PressableStyle())
    }
}
