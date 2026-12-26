import SwiftUI
import UIKit
import IncentivesCore
import IncentivesUI
import DiscoverUI

@main
struct ChineseReelsApp: App {
    @State private var library = ClipLibrary()
    @State private var deck = DeckStore()
    @State private var progress = ProgressStore()
    @State private var incentives = IncentivesStore()
    @State private var discover = DiscoverStore()

    init() {
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(Theme.bg)
        appearance.shadowColor = UIColor(Theme.stroke)
        let item = UITabBarItemAppearance()
        item.normal.iconColor = UIColor(Theme.textTertiary)
        item.normal.titleTextAttributes = [.foregroundColor: UIColor(Theme.textTertiary)]
        item.selected.iconColor = UIColor(Theme.accent)
        item.selected.titleTextAttributes = [.foregroundColor: UIColor(Theme.accent)]
        appearance.stackedLayoutAppearance = item
        appearance.inlineLayoutAppearance = item
        appearance.compactInlineLayoutAppearance = item
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .incentivesCelebrations()   // must sit INSIDE .environment(incentives) scope
                .environment(library)
                .environment(deck)
                .environment(progress)
                .environment(incentives)
                .environment(discover)
                .tint(Theme.accent)
                .preferredColorScheme(.dark)
                .task {
                    progress.onGoalChange = { incentives.setDailyGoal(xp: $0) }
                    await library.load()
                }
        }
    }
}

struct RootView: View {
    @Environment(DeckStore.self) private var deck
    @Environment(IncentivesStore.self) private var incentives
    @State private var showSettings = false
    @State private var selectedTab: AppTab = .feed
    @State private var feedPlayClipID: String?
    @AppStorage("didOnboard") private var didOnboard = false

    var body: some View {
        mainTabs
            .fullScreenCover(isPresented: Binding(get: { !didOnboard }, set: { _ in })) {
                PackageOnboardingView(playClipID: $feedPlayClipID)
            }
    }

    private var mainTabs: some View {
        TabView(selection: $selectedTab) {
            FeedView(playClipID: $feedPlayClipID)
                .tabItem { Label("Reels", systemImage: "play.rectangle.on.rectangle") }
                .tag(AppTab.feed)
            StudyTabView()
                .tabItem { Label("Study", systemImage: "book") }
                .tag(AppTab.study)
            FlashcardsView()
                .tabItem { Label("Cards", systemImage: "rectangle.stack") }
                .badge(deck.dueCount)
                .tag(AppTab.cards)
            DiscoverTabView(selectedTab: $selectedTab, playClipID: $feedPlayClipID)
                .tabItem { Label("Discover", systemImage: "sparkles") }
                .tag(AppTab.discover)
            IncentivesDashboardView()
                // The dashboard owns its NavigationStack (title + streak badge + bell), so an outer
                // .toolbar can't reach it. Pin the gear in the nav-bar row, just left of the bell,
                // so it never covers dashboard cards.
                .overlay(alignment: .topTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape")
                            .font(.body.weight(.semibold))
                            .frame(width: 36, height: 36)
                            .background(.regularMaterial, in: Circle())
                    }
                    .accessibilityLabel("Settings")
                    .padding(.top, 4)
                    .padding(.trailing, 72)
                }
                .sheet(isPresented: $showSettings) { SettingsView() }
                .tabItem { Label("Progress", systemImage: "flame") }
                .tag(AppTab.progress)
        }
        .tint(Theme.accent)
        .onAppear { syncIncentives() }
        .onChange(of: deck.cards) { syncIncentives() }
    }

    private func syncIncentives() {
        let dict = ChineseDictionary.shared
        incentives.syncDeck(deck.cards.map {
            DeckWordSummary(hanzi: $0.hanzi, hsk: dict?.best($0.hanzi)?.hsk, isMature: $0.isMature)
        })
    }
}
