import SwiftUI

@main
struct FocusApp: App {
    @StateObject private var store = AppStore()
    @StateObject private var screenTime = ScreenTimeManager()
    @StateObject private var social = SocialStore()
    /// Energie uit Apple Health (alleen lezen, alleen op dit toestel).
    @StateObject private var energy = EnergyStore()
    @StateObject private var plus = PlusStore()
    @StateObject private var studyPlan = StudyPlanStore()
    /// Gekozen taal (leeg = volg iOS). Bij een wissel wordt de hele interface opnieuw opgebouwd.
    @Environment(\.scenePhase) private var scenePhase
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
                .environmentObject(energy)
                .environmentObject(plus)
                .environmentObject(studyPlan)
                .environment(\.locale, AppLanguage.locale)
                .id(language)
                // Uitnodigingslinks: focusblok://invite/CODE. Widget en Live Activity: focusblok://today,
                // focusblok://session (het lopende blok opent vanzelf) en focusblok://repeat (iOS 16-widget).
                .onOpenURL { url in
                    if WidgetLinks.isWidgetLink(url) {
                        if url.host == "repeat" { store.repeatLastBlock() } // l10n-ok
                    } else {
                        _ = social.handle(url: url)
                    }
                }
                // Outstudy Plus: prijzen ophalen en controleren of het abonnement nog loopt.
                // Eerst de rechten (lokaal en snel), dan de prijzen (netwerk): Plus hoeft niet op het netwerk te wachten.
                .task {
                    // Lokale meting van betaalmuur en aankoop: alleen tellers op dit toestel.
                    let appStore = store
                    plus.onFunnelEvent = { [weak appStore] event in appStore?.updateFunnel { $0.record(event) } }
                    await plus.refreshEntitlements()
                    await plus.loadProducts()
                }
                // Meldingen kunnen in Instellingen zijn aangezet: dan alsnog de herinnering voor het einde van de proef plannen.
                .onChange(of: scenePhase) { phase in
                    if phase == .active { Task { await plus.scheduleTrialReminder() } }
                }
        }
    }
}
