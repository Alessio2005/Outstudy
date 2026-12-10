import SwiftUI

@main
struct FocusApp: App {
    @StateObject private var store = AppStore()
    @StateObject private var screenTime = ScreenTimeManager()
    @StateObject private var social = SocialStore()
    @StateObject private var plus = PlusStore()
    @StateObject private var studyPlan = StudyPlanStore()
    /// Gekozen taal (leeg = volg iOS). Bij een wissel wordt de hele interface opnieuw opgebouwd.
    @AppStorage(AppLanguage.groupKey, store: FocusShared.defaults) private var language = ""

    init() {
        AppLanguage.syncFromSystemSetting()
        #if DEBUG
        // Voor screenshots in CI: `-appLanguage en` test de taalkeuze in de app (niet die van iOS).
        if let code = UserDefaults.standard.string(forKey: "appLanguage") {
            AppLanguage.set(code == "system" ? nil : code)
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(screenTime)
                .environmentObject(social)
                .environmentObject(plus)
                .environmentObject(studyPlan)
                .environment(\.locale, AppLanguage.locale)
                .id(language)
                // Uitnodigingslinks: focusblok://invite/CODE
                .onOpenURL { url in social.handle(url: url) }
                // Outstudy Plus: prijzen ophalen en controleren of het abonnement nog loopt.
                .task {
                    await plus.loadProducts()
                    await plus.refreshEntitlements()
                }
        }
    }
}
