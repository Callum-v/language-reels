import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import IncentivesCore

/// The whole Progress tab: streak, goal, level, words known, HSK, weekly chart, achievements, reminders.
public struct IncentivesDashboardView: View {
    @Environment(IncentivesStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    StreakCard()
                    DailyGoalCard()
                    LevelCard()
                    WordsKnownCard()
                    WeeklyXPChart()
                    HSKProgressView()
                    AchievementsSection()
                }
                .padding()
            }
            .background(Color.incentivesGroupedBackground)
            .navigationTitle("Progress")
            .toolbar {
                ToolbarItem(placement: .incentivesLeading) { StreakBadge() }
                ToolbarItem(placement: .incentivesTrailing) {
                    NavigationLink { ReminderSettingsView() } label: { Image(systemName: "bell.badge") }
                        .accessibilityLabel("Reminders")
                }
            }
            .onChange(of: scenePhase) { _, phase in if phase == .active { store.refresh() } }
        }
    }
}

/// Shared card chrome.
struct IncentiveCard<Content: View>: View {
    let title: String
    let symbol: String
    let tint: Color
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: symbol)
                .font(.headline)
                .foregroundStyle(tint)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.incentivesCardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// A plain capsule progress bar with an optional second (lighter) segment.
struct ProgressBar: View {
    var fraction: Double
    var secondary: Double = 0
    var tint: Color
    var height: CGFloat = 10

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(tint.opacity(0.15))
                Capsule().fill(tint.opacity(0.35))
                    .frame(width: geo.size.width * min(1, max(0, fraction + secondary)))
                Capsule().fill(tint.gradient)
                    .frame(width: geo.size.width * min(1, max(0, fraction)))
            }
        }
        .frame(height: height)
    }
}

// MARK: - Cross-platform helpers (the app is iOS; these keep `swift build` on a Mac working)

extension Color {
    static var incentivesGroupedBackground: Color {
        #if canImport(UIKit)
        return Color(uiColor: .systemGroupedBackground)
        #else
        return Color.gray.opacity(0.08)
        #endif
    }
    static var incentivesCardBackground: Color {
        #if canImport(UIKit)
        return Color(uiColor: .secondarySystemGroupedBackground)
        #else
        return Color.gray.opacity(0.15)
        #endif
    }
}

extension ToolbarItemPlacement {
    static var incentivesLeading: ToolbarItemPlacement {
        #if os(iOS)
        return .topBarLeading
        #else
        return .automatic
        #endif
    }
    static var incentivesTrailing: ToolbarItemPlacement {
        #if os(iOS)
        return .topBarTrailing
        #else
        return .automatic
        #endif
    }
}

extension View {
    func incentivesInlineTitle() -> some View {
        #if os(iOS)
        return navigationBarTitleDisplayMode(.inline)
        #else
        return self
        #endif
    }
}

#Preview {
    IncentivesDashboardView().environment(IncentivesStore.preview())
}
