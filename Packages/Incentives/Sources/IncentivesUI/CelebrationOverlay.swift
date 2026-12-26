import SwiftUI
import IncentivesCore

struct CelebrationOverlay: ViewModifier {
    @Environment(IncentivesStore.self) private var store

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let gain = store.lastXPGain {
                    XPToast(gain: gain)
                        .padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .task(id: gain.id) {
                            try? await Task.sleep(for: .seconds(1.6))
                            withAnimation { store.clearXPGain(gain.id) }
                        }
                        .allowsHitTesting(false)
                }
            }
            .overlay {
                if let c = store.celebrations.first {
                    ZStack {
                        Color.black.opacity(0.35).ignoresSafeArea()
                        CelebrationCard(reward: c.reward)
                            .padding(32)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { withAnimation(.spring) { store.dismissCelebration(c) } }
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
                    .id(c.id)
                }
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

struct CelebrationCard: View {
    let reward: Reward
    @State private var pop = false

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: reward.symbol)
                .font(.system(size: 64, weight: .bold))
                .foregroundStyle(reward.tint.gradient)
                .scaleEffect(pop ? 1 : 0.4)
                .symbolEffect(.bounce, value: pop)
            Text(reward.title).font(.title2.bold()).multilineTextAlignment(.center)
            Text(reward.subtitle).font(.body).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Text("Tap to continue").font(.caption).foregroundStyle(.tertiary).padding(.top, 4)
        }
        .padding(28)
        .frame(maxWidth: 340)
        .background(.background, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(reward.tint.opacity(0.4), lineWidth: 2))
        .shadow(color: reward.tint.opacity(0.3), radius: 24)
        .onAppear { withAnimation(.spring(response: 0.4, dampingFraction: 0.55)) { pop = true } }
    }
}

public extension View {
    /// Shows "+N XP" toasts and full-screen cards for level-ups, achievements, goals and streak events.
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
