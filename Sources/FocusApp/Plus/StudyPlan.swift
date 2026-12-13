import Foundation

// Tentamenmodus en doelen per vak (Outstudy Plus). Alleen rekenwerk hier; opslag staat in
// StudyPlanStore, schermen in ExamViews.

/// Een tentamen met een datum en een doel in studie-uren voor dat vak.
struct Exam: Codable, Equatable, Identifiable {
    /// Uren-doel van een tentamen zonder eigen keuze (20 uur).
    static let defaultGoalMinutes = 20 * 60

    var id = UUID()
    /// Vak zoals het ook bij studieblokken heet ("Statistiek"). Blokken met dit vak tellen mee.
    var subject: String
    /// Dag van het tentamen (de tijd telt niet).
    var date: Date
    /// Doel: zoveel minuten wil je in totaal voor dit tentamen studeren.
    /// Standaard 20 uur; aanpassen kan in de tentamenmodus (Plus).
    var goalMinutes: Int = Exam.defaultGoalMinutes
    /// Blokken vanaf deze dag tellen mee. Standaard de dag waarop je het tentamen toevoegde.
    var countFrom: Date = Date()
}

/// Een doel per week voor een vak ("3 uur Statistiek per week").
struct SubjectGoal: Codable, Equatable, Identifiable {
    var id = UUID()
    var subject: String
    var weeklyMinutes: Int
}

/// Alles wat in exams.json staat.
struct StudyPlanData: Codable, Equatable {
    var exams: [Exam] = []
    var goals: [SubjectGoal] = []
}

/// Vakken vergelijken zonder op hoofdletters of spaties te struikelen ("statistiek " = "Statistiek").
enum SubjectKey {
    static func normalized(_ subject: String) -> String {
        subject.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    static func matches(_ a: String, _ b: String) -> Bool {
        let na = normalized(a)
        return !na.isEmpty && na == normalized(b)
    }
}

/// Het plan voor één tentamen op één dag.
struct ExamPlan: Equatable {
    /// Dagen tot het tentamen: 0 = vandaag, 1 = morgen.
    let daysLeft: Int
    /// Al gestudeerd voor dit vak sinds `countFrom` (ook vandaag).
    let studiedMinutes: Int
    let goalMinutes: Int
    /// Wat je vandaag nog moet doen om het doel gelijkmatig te halen.
    let todayRemaining: Int
    /// Doel per dag, gerekend vanaf het begin van vandaag.
    let perDay: Int
    /// Loop je op schema (minstens zoveel gestudeerd als bij een gelijk tempo hoort)?
    let onTrack: Bool

    var remainingMinutes: Int { max(goalMinutes - studiedMinutes, 0) }
    var progress: Double { goalMinutes > 0 ? min(Double(studiedMinutes) / Double(goalMinutes), 1) : 0 }
    var isPast: Bool { daysLeft < 0 }
    var goalReached: Bool { studiedMinutes >= goalMinutes }

    /// Voorgestelde lengte voor het volgende blok: wat vandaag nog moet, afgerond op 5 minuten,
    /// tussen 15 en 90 minuten (langer werkt beter in rondes).
    var suggestedBlockMinutes: Int {
        let rounded = Int((Double(todayRemaining) / 5).rounded(.up)) * 5
        return min(max(rounded, 15), 90)
    }
}

enum ExamPlanner {
    /// Rekent het plan uit. `sessions` mag alle blokken bevatten; alleen blokken van dit vak vanaf
    /// `countFrom` tellen. Ook niet afgeronde blokken tellen mee met hun gefocuste minuten: die tijd
    /// is echt gestudeerd.
    static func plan(for exam: Exam, sessions: [StudySession], now: Date = Date(), calendar: Calendar = .current) -> ExamPlan {
        let today = calendar.startOfDay(for: now)
        let examDay = calendar.startOfDay(for: exam.date)
        let start = calendar.startOfDay(for: exam.countFrom)
        let daysLeft = calendar.dateComponents([.day], from: today, to: examDay).day ?? 0

        let relevant = sessions.filter { SubjectKey.matches($0.subject, exam.subject) && $0.startedAt >= start }
        let studied = relevant.reduce(0) { $0 + $1.focusedMinutes }
        let studiedToday = relevant.filter { $0.startedAt >= today }.reduce(0) { $0 + $1.focusedMinutes }
        let beforeToday = studied - studiedToday

        // Studiedagen: vandaag tot en met de dag voor het tentamen. Op de dag zelf (of daarna) is er
        // geen planning meer; dan telt vandaag als laatste dag.
        let studyDays = max(daysLeft, 1)
        let remainingAtStart = max(exam.goalMinutes - beforeToday, 0)
        let perDay = daysLeft < 0 ? 0 : Int((Double(remainingAtStart) / Double(studyDays)).rounded(.up))
        let todayRemaining = max(perDay - studiedToday, 0)

        // Op schema: wat je tot en met gisteren had moeten doen bij een gelijk tempo sinds de start.
        let totalDays = max(calendar.dateComponents([.day], from: start, to: examDay).day ?? 1, 1)
        let elapsed = min(max(calendar.dateComponents([.day], from: start, to: today).day ?? 0, 0), totalDays)
        let expected = Int(Double(exam.goalMinutes) * Double(elapsed) / Double(totalDays))
        let onTrack = beforeToday >= expected || studied >= exam.goalMinutes

        return ExamPlan(daysLeft: daysLeft, studiedMinutes: studied, goalMinutes: exam.goalMinutes,
                        todayRemaining: todayRemaining, perDay: perDay, onTrack: onTrack)
    }

    /// Komende tentamens (vandaag en later), het dichtstbijzijnde eerst.
    static func upcoming(_ exams: [Exam], now: Date = Date(), calendar: Calendar = .current) -> [Exam] {
        let today = calendar.startOfDay(for: now)
        return exams.filter { calendar.startOfDay(for: $0.date) >= today }.sorted { $0.date < $1.date }
    }

    static func past(_ exams: [Exam], now: Date = Date(), calendar: Calendar = .current) -> [Exam] {
        let today = calendar.startOfDay(for: now)
        return exams.filter { calendar.startOfDay(for: $0.date) < today }.sorted { $0.date > $1.date }
    }
}

enum GoalProgress {
    /// Minuten voor dit vak in de huidige week (begin van de week volgens de regio van de iPhone).
    static func minutesThisWeek(subject: String, sessions: [StudySession], now: Date = Date(), calendar: Calendar = .current) -> Int {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return 0 }
        return sessions
            .filter { SubjectKey.matches($0.subject, subject) && week.contains($0.startedAt) }
            .reduce(0) { $0 + $1.focusedMinutes }
    }
}
