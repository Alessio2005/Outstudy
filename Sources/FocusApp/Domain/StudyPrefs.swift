import Foundation

/// Antwoorden uit de onboarding en wat de app daarmee doet, plus het laatste blok (voor
/// "Herhaal laatste blok") en het volgende geplande blok. Staat alleen op dit toestel
/// (`prefs.json`, naast het profiel). Alle velden zijn optioneel, zodat oudere bestanden en
/// nieuwe velden elkaar nooit breken.
struct StudyPrefs: Codable, Equatable {
    var distraction: Distraction?
    var studyMoment: StudyMoment?
    var weeklyGoalHours: Int?
    var lastBlock: LastBlock?
    /// Tijdstip van het volgende blok dat de gebruiker op het resultaatscherm plande.
    var nextPlanned: Date?
    // Uitgebreide onboarding (13 stappen). Allemaal optioneel: een overgeslagen vraag blijft nil.
    var level: StudyLevel?
    var challenge: StudyChallenge?
    /// Gewenste standaardduur van een blok, in minuten.
    var blockMinutes: Int?
    var examHorizon: ExamHorizon?
    var company: StudyCompany?
    /// Geschatte stappen op een gewone dag (zelf opgegeven, niet gemeten). Bepaalt het wandeldoel.
    var stepHabit: StepHabit?
    /// Stap van de onboarding (`OnboardingSlide.rawValue`) waar je was, zodat je na het sluiten van
    /// de app verdergaat waar je bleef. Leeg zodra de onboarding klaar is.
    var onboardingStep: Int?
    /// Wekelijkse herinnering om je week te bekijken. Alleen `true` nadat de gebruiker die zelf aanzette.
    var weeklyReview: Bool?

    /// Weekdoel in uren. Zonder antwoord: 5 uur (een rustige start voor de meeste studenten).
    var weeklyGoal: Int { weeklyGoalHours ?? WeeklyGoal.defaultHours }

    /// Staat de wekelijkse herinnering aan? Zonder keuze: uit.
    var weeklyReviewOn: Bool { weeklyReview ?? false }
}

// `LastBlock` staat in Sources/WidgetShared/WidgetBridge.swift (gedeeld met de widget).

/// Vraag 1: wat leidt je het meest af? Bepaalt de tip bij de appkiezer en de naam van je eerste lijst.
enum Distraction: String, Codable, CaseIterable, Identifiable {
    case social, video, games, chat
    var id: String { rawValue }

    var title: String {
        switch self {
        case .social: return L("Social media", comment: "Onboarding: wat leidt je af")
        case .video: return L("Video's", comment: "Onboarding: wat leidt je af")
        case .games: return L("Games", comment: "Onboarding: wat leidt je af")
        case .chat: return L("Berichten", comment: "Onboarding: wat leidt je af")
        }
    }

    var systemImage: String {
        switch self {
        case .social: return "person.2"
        case .video: return "play.rectangle"
        case .games: return "gamecontroller"
        case .chat: return "bubble.left.and.bubble.right"
        }
    }

    /// Tip bij de appkiezer van iOS. Die kiezer toont categorieën, en populaire apps staan niet
    /// altijd in de categorie die je verwacht (Instagram bleek bij een test niet onder Sociale
    /// netwerken te staan). Daarom ook: zoek losse apps op.
    var pickerTip: String {
        switch self {
        case .social:
            return L("Tip: kies Sociale netwerken en zoek ook losse apps zoals Instagram en TikTok op. Die staan soms in een andere categorie.")
        case .video:
            return L("Tip: kies Amusement en zoek losse apps zoals YouTube en Netflix op.")
        case .games:
            return L("Tip: kies de categorie Games, dan gaan ook nieuwe games vanzelf op slot.")
        case .chat:
            return L("Tip: kies losse chat-apps zoals WhatsApp of Snapchat. Bellen en Berichten van iOS blijven altijd werken.")
        }
    }

    /// Naam voor de eerste blokkeerlijst, zodat het lopende blok zegt wat er op slot zit.
    var listName: String { title }
}

/// Vraag 2: wanneer studeer je meestal? Bepaalt het voorgestelde tijdstip van je volgende blok.
enum StudyMoment: String, Codable, CaseIterable, Identifiable {
    case morning, afternoon, evening, varies
    var id: String { rawValue }

    var title: String {
        switch self {
        case .morning: return L("Ochtend", comment: "Onboarding: wanneer studeer je")
        case .afternoon: return L("Middag", comment: "Onboarding: wanneer studeer je")
        case .evening: return L("Avond", comment: "Onboarding: wanneer studeer je")
        case .varies: return L("Wisselend", comment: "Onboarding: wanneer studeer je")
        }
    }

    /// Voorgesteld uur en minuut voor een volgend blok.
    var suggestedTime: (hour: Int, minute: Int)? {
        switch self {
        case .morning: return (9, 0)
        case .afternoon: return (14, 0)
        case .evening: return (19, 30)
        case .varies: return nil
        }
    }
}

/// Vraag 3: hoeveel uur per week wil je halen? Wordt het weekdoel.
enum WeeklyGoal {
    static let options = [3, 5, 10, 15, 20]
    static let defaultHours = 5
}

extension StudyPrefs {
    /// Voorstel voor het volgende blok: morgen op je vaste moment, of morgen op hetzelfde uur
    /// als nu (afgerond op een kwartier) als je moment wisselt of nog onbekend is.
    func suggestedNextBlock(after now: Date, calendar: Calendar = .current) -> Date {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) ?? now
        if let time = studyMoment?.suggestedTime,
           let date = calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: tomorrow) {
            return date
        }
        let parts = calendar.dateComponents([.hour, .minute], from: now)
        let minute = ((parts.minute ?? 0) / 15) * 15
        return calendar.date(bySettingHour: parts.hour ?? 9, minute: minute, second: 0, of: tomorrow) ?? tomorrow
    }
}
