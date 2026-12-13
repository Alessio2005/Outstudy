import Foundation

/// De ene volgende stap die Vandaag bovenaan voorstelt, in één zin.
///
/// Doel: een nieuwe student ziet in drie seconden wat er nu moet gebeuren, zonder eerst weekring,
/// planning en ranglijst te hoeven lezen. De volgorde zit hier (en niet in de view) zodat ze te
/// testen is: eerst zorgen dat blokkeren echt kan, dan het eerste blok, dan een vaste studietijd of
/// herhalen wat je vorige keer deed.
enum NextStep: Equatable {
    /// Schermtijd-toestemming ontbreekt: zonder die kan iOS niets blokkeren.
    case allowBlocking
    /// Toestemming is er, maar de blokkeerlijst is leeg.
    case chooseApps
    /// Nog nooit een blok gedaan.
    case firstBlock
    /// Een vaste studietijd loopt nu.
    case plannedBlockNow
    /// Het weekdoel is gehaald; extra blokken zijn bonus.
    case weekGoalReached
    /// Er is een vorig blok om met één tik opnieuw in te vullen.
    case repeatLast
    /// Gewoon een nieuw blok starten.
    case startBlock

    struct Input: Equatable {
        var screenTimeAuthorized: Bool
        var listHasSelection: Bool
        var hasFinishedBlock: Bool
        var plannedBlockNow: Bool
        var weekGoalReached: Bool
        var hasLastBlock: Bool
    }

    static func resolve(_ input: Input) -> NextStep {
        if !input.screenTimeAuthorized { return .allowBlocking }
        if !input.listHasSelection { return .chooseApps }
        if !input.hasFinishedBlock { return .firstBlock }
        if input.plannedBlockNow { return .plannedBlockNow }
        if input.weekGoalReached { return .weekGoalReached }
        if input.hasLastBlock { return .repeatLast }
        return .startBlock
    }

    /// Wat de knop op de kaart doet. Bij de andere stappen hoort geen knop: de zwevende knop
    /// *Start studieblok* is dan de actie, en twee knoppen met hetzelfde doel zijn ruis.
    enum Action: Equatable {
        case requestPermission
        case openBlocking
        case repeatLast
    }

    var action: Action? {
        switch self {
        case .allowBlocking: return .requestPermission
        case .chooseApps: return .openBlocking
        case .repeatLast: return .repeatLast
        case .firstBlock, .plannedBlockNow, .weekGoalReached, .startBlock: return nil
        }
    }
}

extension LastBlock {
    /// Eén regel: taak, vak en duur, bijv. "Hoofdstuk 3 · Statistiek · 25 min".
    var summary: String {
        let duration = plan.isPomodoro
            ? L("\(plan.rounds) × \(plan.focusMinutes) min", comment: "Pomodoro: rondes × minuten")
            : L("\(plan.focusMinutes) min", comment: "Duur van een blok")
        return [task, subject, duration].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}
