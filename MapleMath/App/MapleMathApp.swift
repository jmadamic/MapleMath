import SwiftUI

@main
struct MapleMathApp: App {
    @State private var settings = AppSettings()
    @State private var leaderboards = LeaderboardStore()

    init() {
        Ads.start()
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(settings)
                .environment(leaderboards)
                .tint(Theme.maple)
        }
    }
}
