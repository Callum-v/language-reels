import SwiftUI
import UIKit

struct AchievementToastModifier: ViewModifier {
    @Environment(ProgressStore.self) private var progress
    @Environment(DeckStore.self) private var deck

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let a = progress.recentlyUnlocked {
                    HStack(spacing: 12) {
                        Image(systemName: a.symbol)
                            .font(.title2)
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(Color.accentColor))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Achievement unlocked").font(.caption).foregroundStyle(.secondary)
                            Text(a.title).font(.headline)
                            Text(a.detail).font(.caption)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(12)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
                    .shadow(radius: 10)
                    .padding(.horizontal)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .onTapGesture { dismiss() }
                    .task(id: a.id) {
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                        try? await Task.sleep(for: .seconds(3))
                        dismiss()
                    }
                }
            }
            .animation(.spring(duration: 0.4), value: progress.recentlyUnlocked)
            .onChange(of: deck.cards.count) { progress.checkAchievements(deck: deck) }
            .onChange(of: deck.knownCount) { progress.checkAchievements(deck: deck) }
    }

    private func dismiss() { progress.recentlyUnlocked = nil }
}

extension View {
    func achievementToast() -> some View { modifier(AchievementToastModifier()) }
}
