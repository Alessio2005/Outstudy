import Foundation

/// Koppeling tussen de app en de widget, de Live Activity en de opdracht "Herhaal laatste blok".
/// Los bestand, zodat AppStore.swift alleen een paar aanroepen nodig heeft.
extension AppStore {
    /// Zet de cijfers voor de widget klaar en brengt de Live Activity in de juiste stand.
    /// Aangeroepen na starten, afronden, pauzetegoed en bij elke keer dat de app open gaat.
    func publishWidgets(now: Date = Date()) {
        let snapshot = WidgetSnapshot.make(
            sessions: sessions.map { ($0.startedAt, $0.focusedMinutes) },
            now: now,
            // Weekdoel: zodra de app een weekdoel heeft, hier invullen (minuten). Zonder doel toont de
            // ring het weekritme: op hoeveel van de 7 dagen je studeerde.
            goalMinutes: nil,
            last: WidgetBridge.lastBlock,
            activeStart: active?.startedAt,
            activeEnd: active?.endsAt
        )
        WidgetBridge.publish(snapshot)
        LiveActivityController.sync(active, attempts: attempts, now: now)
    }

    /// Onthoudt het gestarte blok voor "Herhaal laatste blok".
    func rememberLastBlock(task: String, subject: String, plan: SessionPlan, list: BlockList, strict: Bool) {
        WidgetBridge.lastBlock = LastBlock(task: task, subject: subject, plan: plan, listID: list.id, strict: strict)
    }

    /// Het laatste blok, zoals het opnieuw zou starten (nil als er nog geen is of de lijst weg is).
    var repeatableBlock: (last: LastBlock, list: BlockList)? {
        guard let last = WidgetBridge.lastBlock,
              let list = lists.first(where: { $0.id == last.listID }) ?? lists.first(where: \.hasSelection)
        else { return nil }
        return (last, list)
    }

    /// Start hetzelfde blok als de vorige keer. Lukt dat niet (geen eerder blok, geen toestemming,
    /// lege blokkeerlijst), dan legt `lastError` uit wat er nodig is.
    func repeatLastBlock() {
        guard active == nil else { return }
        guard let block = repeatableBlock else {
            lastError = L("Er is nog geen vorig blok om te herhalen. Start een blok op Vandaag.")
            return
        }
        start(task: block.last.task, subject: block.last.subject, plan: block.last.plan,
              list: block.list, strict: block.last.strict)
    }

    /// Voert een verzoek uit van de widgetknop of Siri, als dat er is.
    func handleRepeatRequest() {
        guard WidgetBridge.takeRepeatRequest() else { return }
        if Self.canBlock {
            repeatLastBlock()
        } else {
            // Bij een koude start kent iOS de Schermtijd-toestemming soms pas na een moment.
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                repeatLastBlock()
            }
        }
    }

    /// Live Activity aan of uit zetten tijdens een blok (HIG: makkelijk uit te zetten in de app).
    func setLiveActivityEnabled(_ enabled: Bool) {
        WidgetBridge.liveActivityEnabled = enabled
        LiveActivityController.sync(active, attempts: attempts)
        objectWillChange.send()
    }
}
