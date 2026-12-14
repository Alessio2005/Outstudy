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
    /// `focusblok://repeat` komt ook uit een webpagina of andere app: eerst bevestigen voordat er een blok start.
    @State private var confirmRepeatLink = false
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
                        if url.host == "repeat", store.active == nil { confirmRepeatLink = true } // l10n-ok
                    } else {
                        _ = social.handle(url: url)
                    }
                }
                .alert("Uitnodiging", isPresented: Binding(
                    get: { social.inviteToConfirm != nil },
                    set: { if !$0 { social.inviteToConfirm = nil } }
                )) {
                    Button("Vrienden worden") { social.confirmInvite() }
                    Button("Annuleer", role: .cancel) {}
                } message: {
                    Text("Wil je vrienden worden met de maker van deze uitnodiging? Die persoon ziet dan je gebruikersnaam en de cijfers die je deelt.")
                }
                .alert("Vorig blok herhalen?", isPresented: $confirmRepeatLink) {
                    Button("Start blok") { store.repeatLastBlock() }
                    Button("Annuleer", role: .cancel) {}
                } message: {
                    Text("Een link wil je vorige blok opnieuw starten. Je geblokkeerde apps blijven dicht tot het blok afloopt.")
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
