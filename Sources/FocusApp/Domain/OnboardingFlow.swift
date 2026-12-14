import Foundation

/// De onboarding in dertien stappen en wat elk antwoord in de app verandert.
///
/// Alles hier is pure logica (geen SwiftUI), zodat de volgorde, het overslaan en de gevolgen van
/// antwoorden getest kunnen worden. De vragen zijn optioneel; alleen Schermtijd (om te kunnen
/// blokkeren) is nodig voor een eerste blok, en ook dat kan met "Later".
enum OnboardingSlide: Int, CaseIterable, Identifiable {
    case welcome, level, distraction, challenge, moment, blockLength, goal, exams, company, steps, plan, apps, firstBlock
    var id: Int { rawValue }

    static let total = allCases.count

    /// Nummer voor "x van 13" (begint bij 1).
    var number: Int { rawValue + 1 }

    /// Vragen kun je overslaan; welkom, plan, apps en eerste blok zijn geen vragen.
    var isQuestion: Bool { (Self.level.rawValue...Self.steps.rawValue).contains(rawValue) }

    var next: OnboardingSlide? { Self(rawValue: rawValue + 1) }
    var previous: OnboardingSlide? { Self(rawValue: rawValue - 1) }

    /// Waar de onboarding hervat: de laatst bereikte stap, of het begin als er niets bewaard is.
    /// Het eerste blok vraagt toestemming en apps; zijn die er niet (meer), dan hervat je bij de
    /// Schermtijd-stap, zodat je nooit op een startknop zonder werkende blokkade belandt.
    static func resume(from step: Int?, canStartFirstBlock: Bool) -> OnboardingSlide {
        guard let step, let slide = Self(rawValue: step) else { return .welcome }
        if slide == .firstBlock && !canStartFirstBlock { return .apps }
        return slide
    }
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

/// Hoeveel stappen zet je op een gewone dag? Een schatting uit je hoofd: er wordt niets gekoppeld of
/// gemeten. Bepaalt je wandeldoel voor pauzes tussen blokken; staat alleen op dit toestel.
enum StepHabit: String, Codable, CaseIterable, Identifiable {
    case few, some, many, lots
    var id: String { rawValue }

    var title: String {
        switch self {
        case .few: return L("Minder dan 4.000", comment: "Onboarding: stappen per dag")
        case .some: return L("4.000 tot 8.000", comment: "Onboarding: stappen per dag")
        case .many: return L("8.000 tot 12.000", comment: "Onboarding: stappen per dag")
        case .lots: return L("Meer dan 12.000", comment: "Onboarding: stappen per dag")
        }
    }

    var systemImage: String {
        switch self {
        case .few: return "figure.stand"
        case .some: return "figure.walk"
        case .many: return "figure.walk.motion"
        case .lots: return "figure.run"
        }
    }

    /// Wandeldoel per dag: een zachte stap boven wat je al doet, en nooit meer dan 10.000.
    var dailyGoal: Int {
        switch self {
        case .few: return 4_000
        case .some: return 6_000
        case .many: return 8_000
        case .lots: return 10_000
        }
    }

    /// Ongeveer zoveel stappen zet je in 10 minuten wandelen.
    static let stepsPerWalkBreak = 1_000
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

    /// Duur van het eerste blok in de onboarding: kort voor wie moeite heeft met beginnen.
    var firstBlockMinutes: Int {
        challenge == .starting ? min(defaultBlockMinutes, StudyChallenge.startingBlockMinutes) : defaultBlockMinutes
    }

    /// De ranglijst staat op Vandaag, tenzij je liever alleen studeert.
    var showsRankOnHome: Bool { company != .solo }

    /// Vandaag wijst op tentamens als er er een in aantocht is en er nog geen is ingesteld.
    func suggestsExamSetup(hasExams: Bool) -> Bool {
        (examHorizon?.isNear ?? false) && !hasExams
    }

    /// Wandeldoel per dag uit je antwoord; nil als je die vraag oversloeg.
    var stepGoal: Int? { stepHabit?.dailyGoal }

    /// Weekdoel uit je antwoord, anders de suggestie bij je niveau, anders de standaard.
    var suggestedGoal: Int { weeklyGoalHours ?? level?.suggestedGoalHours ?? WeeklyGoal.defaultHours }

    // MARK: Zichtbaar in "Jouw studieplan"

    /// Waarom het weekdoel zo is: een suggestie bij je niveau, als je zelf niets koos.
    var goalPlanDetail: String? {
        guard weeklyGoalHours == nil, let level else { return nil }
        return L("Voorgesteld voor \(level.title)", comment: "Onboarding: waarom dit weekdoel, bijv. Voorgesteld voor HBO")
    }

    /// Waarom het eerste blok korter is dan je standaardblok.
    var firstBlockPlanDetail: String? {
        guard challenge == .starting, defaultBlockMinutes > firstBlockMinutes else { return nil }
        return L("Kort, omdat beginnen het lastigst is", comment: "Onboarding: waarom het eerste blok kort is")
    }

    /// Of de ranglijst op Vandaag staat; alleen als je die vraag beantwoordde.
    var rankPlanValue: String? {
        guard let company else { return nil }
        return company == .solo ? L("Niet op Vandaag", comment: "Onboarding: ranglijst verborgen") : L("Op Vandaag", comment: "Onboarding: ranglijst zichtbaar")
    }

    /// Wandeldoel in je plan; alleen als je de stappenvraag beantwoordde.
    var stepsPlanValue: String? {
        guard let goal = stepGoal else { return nil }
        return L("\(goal.formatted(.number.locale(AppLanguage.locale))) stappen", comment: "Stappen vandaag, bijv. 5.240 stappen")
    }

    /// Wat Vandaag met je tentamenantwoord doet; niets als je geen tentamens hebt of overgeslagen hebt.
    var examPlanValue: String? {
        switch examHorizon {
        case .soon, .mid: return L("Stel het in via Plannen", comment: "Onboarding: tentamen op komst")
        case .later: return L("Nog niet nodig", comment: "Onboarding: tentamen later")
        case .noExams, .none: return nil
        }
    }

    /// Is er minstens één onboardingvraag beantwoord?
    var hasOnboardingAnswers: Bool {
        distraction != nil || studyMoment != nil || weeklyGoalHours != nil || level != nil
            || challenge != nil || blockMinutes != nil || examHorizon != nil || company != nil
            || stepHabit != nil
    }
}
