import SwiftUI

@main
struct FocusApp: App {
    @StateObject private var store = AppStore()
    @StateObject private var screenTime = ScreenTimeManager()
    @StateObject private var social = SocialStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(screenTime)
                .environmentObject(social)
                // Uitnodigingslinks: focusblok://invite/CODE
                .onOpenURL { url in social.handle(url: url) }
        }
    }
}
