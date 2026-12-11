import AppIntents
import Foundation

/// "Herhaal laatste blok": de startknop op de widget, en een opdracht voor Siri, Opdrachten en de
/// Actieknop. Start hetzelfde blok als de vorige keer (taak, duur, rondes, blokkeerlijst).
///
/// Starten kan alleen in de app zelf: daar staan de blokkeerlijsten en alleen de app mag een
/// Live Activity beginnen. Daarom opent deze opdracht de app en zet hij een verzoek klaar dat de app
/// meteen uitvoert (zie `AppStore.handleRepeatRequest`). Dat werkt ongeacht in welk proces iOS
/// `perform()` draait (widgetextensie of app).
struct RepeatLastBlockIntent: AppIntent {
    static var title: LocalizedStringResource = "Herhaal laatste blok"
    static var description = IntentDescription("Start hetzelfde studieblok als de vorige keer, met dezelfde apps op slot.")
    static var openAppWhenRun: Bool = true

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        WidgetBridge.requestRepeat()
        NotificationCenter.default.post(name: .outstudyRepeatRequested, object: nil)
        return .result()
    }
}

extension Notification.Name {
    /// Gepost als de opdracht in het app-proces draait, zodat de app niet op een scènewissel hoeft te wachten.
    static let outstudyRepeatRequested = Notification.Name("outstudy.repeatRequested") // l10n-ok
}
