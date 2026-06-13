import SwiftUI

@main
struct ForgeWatchApp: App {
    @StateObject private var watchModel = WatchScoreModel()

    var body: some Scene {
        WindowGroup {
            WatchContentView()
                .environmentObject(watchModel)
        }
    }
}
