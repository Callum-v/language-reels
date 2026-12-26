import SwiftUI

/// Short "how to use this app" card list.
struct TipsView: View {
    private let tips: [(symbol: String, title: String, text: String)] = [
        ("play.rectangle.on.rectangle", "Watch reels", "Swipe up for the next clip. Each line is shown with pinyin so you can read along as you listen."),
        ("hand.tap", "Tap any word", "Tap a word in the subtitles to see its meaning, hear it, and add it to your flashcards."),
        ("rectangle.stack", "Review every day", "The Cards tab brings words back just before you'd forget them. Five minutes a day beats an hour once a week."),
        ("flame", "Keep your streak", "Earn XP for watching, adding words and reviewing. A small daily goal is the secret."),
        ("speaker.wave.2", "Say it out loud", "Repeat each sentence after the speaker. Your tones will improve faster than you expect.")
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.s3) {
                ForEach(tips.indices, id: \.self) { i in
                    HStack(alignment: .top, spacing: Theme.s3) {
                        Image(systemName: tips[i].symbol)
                            .font(.title3)
                            .foregroundStyle(Theme.accent)
                            .frame(width: 36)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(tips[i].title).font(Theme.headline).foregroundStyle(Theme.textPrimary)
                            Text(tips[i].text).font(Theme.body).foregroundStyle(Theme.textSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(Theme.s4)
                    .cardStyle()
                }
            }
            .padding(Theme.s4)
        }
        .screenBackground()
        .navigationTitle("How to use this app")
        .navigationBarTitleDisplayMode(.inline)
    }
}
