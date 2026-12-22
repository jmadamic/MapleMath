import SwiftUI

@main
struct MapleMathApp: App {
    @State private var settings = AppSettings()
    @State private var leaderboards = LeaderboardStore()
    @State private var achievements = AchievementStore()

    init() {
        Ads.start()
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(settings)
                .environment(leaderboards)
                .environment(achievements)
                .task { achievements.creditPastRuns(leaderboards.entries) }
                .tint(Theme.maple)
        }
    }
}
