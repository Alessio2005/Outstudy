import Foundation

/// Teksten voor plekken die anderen kunnen zien: meldingen (ook op het vergrendelscherm)
/// en het blokkeerscherm. De taaknaam staat er alleen in als de gebruiker dat zelf aanzet.
enum PrivacyText {
    static func focusRoundBody(round: Int, task: String, showTask: Bool) -> String {
        let trimmed = task.trimmingCharacters(in: .whitespacesAndNewlines)
        guard showTask, !trimmed.isEmpty else { return L("Ronde \(round) begint. Tijd om te focussen.", comment: "Melding") }
        return L("Ronde \(round) begint: \(trimmed)", comment: "Melding met taaknaam")
    }

    static func shieldLines(task: String, minutesLeft: Int, isPomodoro: Bool, strict: Bool, showTask: Bool) -> [String] {
        var lines: [String] = []
        let trimmed = task.trimmingCharacters(in: .whitespacesAndNewlines)
        if showTask, !trimmed.isEmpty { lines.append(L("Taak: \(trimmed)", comment: "Blokkeerscherm")) }
        lines.append(isPomodoro
            ? L("Nog \(minutesLeft) min tot je pauze.", comment: "Blokkeerscherm")
            : L("Nog \(minutesLeft) min tot het einde.", comment: "Blokkeerscherm"))
        if !strict { lines.append(L("Pauzetegoed gebruiken kan in FocusBlok.", comment: "Blokkeerscherm")) }
        return lines
    }
}
