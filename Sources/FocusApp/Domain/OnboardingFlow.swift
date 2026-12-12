import Foundation

/// De onboarding in twaalf stappen en wat elk antwoord in de app verandert.
///
/// Alles hier is pure logica (geen SwiftUI), zodat de volgorde, het overslaan en de gevolgen van
/// antwoorden getest kunnen worden. De vragen zijn optioneel; alleen Schermtijd (om te kunnen
/// blokkeren) is nodig voor een eerste blok, en ook dat kan met "Later".
enum OnboardingSlide: Int, CaseIterable, Identifiable {
    case welcome, level, distraction, challenge, moment, blockLength, goal, exams, company, plan, apps, firstBlock
    var id: Int { rawValue }

    static let total = allCases.count

    /// Nummer voor "x van 12" (begint bij 1).
    var number: Int { rawValue + 1 }

    /// Vragen kun je overslaan; welkom, plan, apps en eerste blok zijn geen vragen.
    var isQuestion: Bool { (Self.level.rawValue...Self.company.rawValue).contains(rawValue) }

    var next: OnboardingSlide? { Self(rawValue: rawValue + 1) }
    var previous: OnboardingSlide? { Self(rawValue: rawValue - 1) }
}

/// Eigen weekdoel-suggesties bij het niveau; een suggestie, geen onderzoeksresultaat.
enum StudyLevel: String, Codable, CaseIterable, Identifiable {
    case mbo, hbo, university, other
    var id: String { rawValue }

    var title: String {
        switch self {
        case .mbo: return L("MBO", comment: "Onboarding: niveau")
        case .hbo: return L("HBO", comment: "Onboarding: niveau")
        case .university: return L("Universiteit", comment: "Onboarding: niveau")
        case .other: return L("Anders", comment: "Onboarding: niveau")
        }
    }

    /// Voorgesteld weekdoel in uren (altijd een van `WeeklyGoal.options`).
    var suggestedGoalHours: Int {
        switch self {
        case .mbo, .hbo: return 10
        case .university: return 15
        case .other: return 5
        }
    }
}

/// Wat is het lastigst aan studeren? Bepaalt de eerste blokduur en de tip in je plan.
enum StudyChallenge: String, Codable, CaseIterable, Identifiable {
    case starting, focus, planning, pressure
    var id: String { rawValue }

    var title: String {
        switch self {
        case .starting: return L("Beginnen", comment: "Onboarding: wat is lastig")
        case .focus: return L("Gefocust blijven", comment: "Onboarding: wat is lastig")
        case .planning: return L("Je studie plannen", comment: "Onboarding: wat is lastig")
        case .pressure: return L("Druk van tentamens", comment: "Onboarding: wat is lastig")
        }
    }

    var systemImage: String {
        switch self {
        case .starting: return "figure.walk"
        case .focus: return "scope"
        case .planning: return "calendar"
        case .pressure: return "exclamationmark.bubble"
        }
    }

    var tip: String {
        switch self {
        case .starting: return L("Je eerste blok is kort: 15 minuten. Beginnen is het moeilijkst, en een klein begin telt al.")
        case .focus: return L("Je apps gaan op slot en alles wat je te binnen schiet zet je op de parkeerlijst. Zo blijf je zitten.")
        case .planning: return L("Plan je volgende blok meteen na elk blok. Dan hoef je niet meer te kiezen wanneer.")
        case .pressure: return L("Kleine blokken met rust ertussen. Een gemiste dag kost niets.")
        }
    }

    /// Wie moeite heeft met beginnen, krijgt een eerste blok van 15 minuten.
    static let startingBlockMinutes = 15
}

/// Hoe ver is je volgende tentamen? Bepaalt of Vandaag je helpt een tentamen in te stellen.
enum ExamHorizon: String, Codable, CaseIterable, Identifiable {
    case soon, mid, later, noExams
    var id: String { rawValue }

    var title: String {
        switch self {
        case .soon: return L("Binnen 2 weken", comment: "Onboarding: tentamen")
        case .mid: return L("Over 2 tot 6 weken", comment: "Onboarding: tentamen")
        case .later: return L("Later", comment: "Onboarding: tentamen")
        case .noExams: return L("Geen tentamens", comment: "Onboarding: tentamen")
        }
    }

    var isNear: Bool { self == .soon || self == .mid }
}

/// Alleen of samen? Bepaalt of de ranglijst op Vandaag staat.
enum StudyCompany: String, Codable, CaseIterable, Identifiable {
    case solo, together
    var id: String { rawValue }

    var title: String {
        switch self {
        case .solo: return L("Alleen", comment: "Onboarding: alleen of samen")
        case .together: return L("Met vrienden", comment: "Onboarding: alleen of samen")
        }
    }

    var systemImage: String { self == .solo ? "person" : "person.2" }
}

/// Voorkeuren voor de duur van een blok (zelfde keuzes als op het startscherm).
enum BlockLength {
    static let options = [25, 45, 60, 90]
    static let defaultMinutes = 25
}

// MARK: - Gevolgen in de app

extension StudyPrefs {
    /// Standaardduur van een nieuw blok.
    var defaultBlockMinutes: Int { blockMinutes ?? BlockLength.defaultMinutes }

    /// Duur van het eerste blok in de onboarding: nooit langer dan 25 minuten, ook niet als iemand
    /// 45, 60 of 90 minuten als gewone blokduur koos, en 15 minuten voor wie moeite heeft met beginnen.
    /// Een eerste succes telt zwaarder dan de gewenste duur; de gekozen duur blijft de standaard voor
    /// alle volgende blokken (`defaultBlockMinutes`).
    var firstBlockMinutes: Int {
        let capped = min(defaultBlockMinutes, Self.firstBlockMaxMinutes)
        return challenge == .starting ? min(capped, StudyChallenge.startingBlockMinutes) : capped
    }

    /// Bovengrens voor het eerste blok in de onboarding.
    static let firstBlockMaxMinutes = 25

    /// De ranglijst staat op Vandaag, tenzij je liever alleen studeert.
    var showsRankOnHome: Bool { company != .solo }

    /// Vandaag wijst op tentamens als er er een in aantocht is en er nog geen is ingesteld.
    func suggestsExamSetup(hasExams: Bool) -> Bool {
        (examHorizon?.isNear ?? false) && !hasExams
    }

    /// Weekdoel uit je antwoord, anders de suggestie bij je niveau, anders de standaard.
    var suggestedGoal: Int { weeklyGoalHours ?? level?.suggestedGoalHours ?? WeeklyGoal.defaultHours }

    /// Is er minstens één onboardingvraag beantwoord?
    var hasOnboardingAnswers: Bool {
        distraction != nil || studyMoment != nil || weeklyGoalHours != nil || level != nil
            || challenge != nil || blockMinutes != nil || examHorizon != nil || company != nil
    }
}
