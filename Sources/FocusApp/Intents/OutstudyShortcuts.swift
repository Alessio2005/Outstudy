import AppIntents

/// Opdrachten die iOS zonder instellen aanbiedt (Siri, Spotlight, de Actieknop, Opdrachten).
/// HIG (Live Activities): bied een App Shortcut aan die je Live Activity start.
/// De zinnen staan per taal in AppShortcuts.xcstrings.
struct OutstudyShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: RepeatLastBlockIntent(),
            phrases: [
                "Herhaal laatste blok in \(.applicationName)",
                "Start mijn studieblok in \(.applicationName)",
            ],
            shortTitle: "Herhaal laatste blok",
            systemImageName: "play.fill"
        )
    }
}
