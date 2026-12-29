import SwiftUI
import IncentivesCore

struct CelebrationOverlay: ViewModifier {
    @Environment(IncentivesStore.self) private var store

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                VStack(spacing: 8) {
                    // One at a time; the rest wait their turn.
                    if let c = store.celebrations.first {
                        CelebrationNote(reward: c.reward)
                            .transition(.move(edge: .top).combined(with: .opacity))
                            .task {
                                try? await Task.sleep(for: .seconds(2.5))
                                withAnimation { store.dismissCelebration(c) }
                            }
                            .id(c.id)
                    }
                    if let gain = store.lastXPGain {
                        XPToast(gain: gain)
                            .transition(.move(edge: .top).combined(with: .opacity))
                            .task(id: gain.id) {
                                try? await Task.sleep(for: .seconds(1.6))
                                withAnimation { store.clearXPGain(gain.id) }
                            }
                    }
                }
                .padding(.top, 8)
                .allowsHitTesting(false)   // swipes and taps go through to the reel
            }
            .animation(.spring(duration: 0.35), value: store.lastXPGain)
            .animation(.spring(duration: 0.35), value: store.celebrations.first?.id)
            .sensoryFeedback(.success, trigger: store.celebrations.first?.id) { _, new in new != nil }
    }
}

struct XPToast: View {
    let gain: XPGain
    var body: some View {
        HStack(spacing: 8) {
            if gain.amount > 0 {
                Label("+\(gain.amount) XP", systemImage: "star.fill").foregroundStyle(.purple)
            }
            if let days = gain.streakDays {
                Label("\(days)", systemImage: "flame.fill").foregroundStyle(.orange)
            }
        }
        .font(.subheadline.bold())
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(.regularMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
    }
}

struct CelebrationNote: View {
    let reward: Reward

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: reward.symbol).font(.title2.bold()).foregroundStyle(reward.tint.gradient)
            VStack(alignment: .leading, spacing: 2) {
                Text(reward.title).font(.subheadline.bold())
                Text(reward.subtitle).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(reward.tint.opacity(0.4), lineWidth: 1))
        .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
        .padding(.horizontal, 24)
        .onAppear { AccessibilityNotification.Announcement("\(reward.title). \(reward.subtitle)").post() }
    }
}

public extension View {
    /// Shows "+N XP" toasts and brief notes at the top for level-ups, achievements, goals and streak events.
    /// Put it on the root view; it reads `IncentivesStore` from the environment.
    func incentivesCelebrations() -> some View { modifier(CelebrationOverlay()) }
}

#Preview {
    let store = IncentivesStore.preview()
    return Text("App content")
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .incentivesCelebrations()
        .environment(store)
        .onAppear {
            store.record(.clipFinished(clipID: "preview-new"))
        }
}
