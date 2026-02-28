import SwiftUI

@main
struct SlideGenApp: App {
    @StateObject private var store = PresentationStore()
    @StateObject private var llmService = LLMService()
    @StateObject private var themeStore = ThemeStore()

    init() {
        WatchConnectivityService.shared.activate()
        // ExternalDisplayManagerの初期化（外部ディスプレイ監視開始）
        _ = ExternalDisplayManager.shared
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(store)
                .environmentObject(llmService)
                .environmentObject(themeStore)
        }
    }
}
