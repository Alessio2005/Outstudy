import Foundation

// Gegevensmodellen voor vrienden en het leaderboard. Ze volgen docs/supabase-contract.md.
// Let op: hier staat bewust niets over Schermtijd, gekozen apps, taken of notities.
// Die gegevens verlaten de telefoon nooit.

/// Wat de gebruiker met vrienden deelt. Standaard staat alles uit.
///
/// `xp` is hier **focus-XP**: 1 per gefocuste minuut van afgeronde blokken. Niet de XP uit het profiel: die bevat
/// een bonus die afhangt van pogingen om een geblokkeerde app te openen, en die komen uit Family Controls.
/// Het Apple Developer Program License Agreement verbiedt het delen daarvan (docs/app-store-compliance.md, C-1).
struct SharingSettings: Codable, Equatable {
    var focusMinutes = false
    var xp = false
    var streak = false

    var sharesAnything: Bool { focusMinutes || xp || streak }

    func shares(_ metric: LeaderboardMetric) -> Bool {
        switch metric {
        case .focusMinutes: return focusMinutes
        case .xp: return xp
        case .streak: return streak
        }
    }
}

/// Hoe je inlogt. Oudere sessies op de telefoon kennen dit veld nog niet; dat is een wachtwoordaccount.
enum SignInMethod: String, Codable, Equatable {
    case password, apple, google
}

/// Het eigen account.
/// Er is geen e-mailadres: inloggen gaat met gebruikersnaam en wachtwoord, of met Apple of Google (zonder wachtwoord).
struct Me: Codable, Equatable {
    var id: UUID
    var username: String
    var createdAt: Date
    var timeZone: String?
    var sharing: SharingSettings
    var usernameChangedAt: Date?
    var acceptedPrivacyVersion: String?
    var signInMethod: SignInMethod?

    /// Heeft dit account een wachtwoord? Apple- en Google-accounts niet.
    var hasPassword: Bool { (signInMethod ?? .password) == .password }
}

/// Wat andere gebruikers van je zien: alleen je gebruikersnaam.
struct PublicUser: Codable, Equatable, Identifiable, Hashable {
    var id: UUID
    var username: String
}

struct Friend: Codable, Equatable, Identifiable {
    var user: PublicUser
    var since: Date
    var id: UUID { user.id }
}

struct FriendRequest: Codable, Equatable, Identifiable {
    var id: UUID
    var from: PublicUser
    var to: PublicUser
    var createdAt: Date
}

struct FriendRequests: Codable, Equatable {
    var incoming: [FriendRequest] = []
    var outgoing: [FriendRequest] = []
}

struct Invite: Codable, Equatable {
    /// Bijvoorbeeld "K7Q2-M9XD".
    var code: String
    var expiresAt: Date
    var maxUses: Int?

    /// Link die de app zelf opent (er is nog geen website).
    var appLink: URL { URL(string: "focusblok://invite/\(SocialValidation.normalizedInviteCode(code))")! }
}

enum LeaderboardPeriod: String, Codable, CaseIterable, Identifiable {
    case week, month, all
    var id: String { rawValue }

    var title: String {
        switch self {
        case .week: return "Week"
        case .month: return "Maand"
        case .all: return "Altijd"
        }
    }
}

enum LeaderboardMetric: String, Codable, CaseIterable, Identifiable {
    case focusMinutes, xp, streak
    var id: String { rawValue }

    /// Volgorde in de app.
    static let shown: [LeaderboardMetric] = [.focusMinutes, .xp, .streak]

    var title: String {
        switch self {
        case .focusMinutes: return "Focustijd"
        case .xp: return "Focus-XP"
        case .streak: return "Streak"
        }
    }

    /// Focus-XP en streak zijn een stand van nu, geen optelling over een periode.
    var usesPeriod: Bool { self == .focusMinutes }

    func format(_ value: Int) -> String {
        switch self {
        case .focusMinutes:
            let hours = value / 60, minutes = value % 60
            if hours == 0 { return L("\(minutes) min") }
            return minutes == 0 ? L("\(hours) u", comment: "Uren, kort") : L("\(hours) u \(minutes) min", comment: "Uren en minuten, kort")
        case .xp: return L("\(value) focus-XP")
        case .streak: return L("\(value) dagen", comment: "Streak in dagen (meervoud)")
        }
    }
}

struct LeaderboardEntry: Codable, Equatable, Identifiable {
    var rank: Int
    var user: PublicUser
    var value: Int
    var isMe: Bool
    var id: UUID { user.id }
}

/// Antwoord op een vriendschapsverzoek: meestal een open verzoek, maar met een uitnodigingscode
/// (of als de ander jou al een verzoek stuurde) zijn jullie meteen vrienden.
enum FriendRequestResult: Equatable {
    case requested(FriendRequest)
    case friends(Friend)
}

struct Leaderboard: Codable, Equatable {
    var period: LeaderboardPeriod
    var metric: LeaderboardMetric
    var startsOn: String?
    var entries: [LeaderboardEntry]
    var updatedAt: Date
}

enum ReportReason: String, Codable, CaseIterable, Identifiable {
    case username, cheating, harassment, other
    var id: String { rawValue }

    var title: String {
        switch self {
        case .username: return L("Ongepaste gebruikersnaam")
        case .cheating: return L("Valsspelen met de cijfers")
        case .harassment: return L("Pesten of lastigvallen")
        case .other: return L("Iets anders")
        }
    }
}

/// Wat de app naar de server stuurt (`rpc/upload_stats`): alleen opgetelde cijfers, en alleen wat de
/// gebruiker deelt. Wat niet gedeeld wordt, gaat niet mee (ook de tijdzone niet als er niets gedeeld wordt).
/// Wissen gebeurt op de server zodra je delen uitzet.
struct StatsUpload: Encodable, Equatable {
    struct Day: Codable, Equatable {
        var date: String
        var focusMinutes: Int
    }

    var timeZone: String?
    var days: [Day]?
    var totalFocusMinutes: Int?
    var xp: Int?
    var streak: Int?

    var isEmpty: Bool { days == nil && totalFocusMinutes == nil && xp == nil && streak == nil }

    /// Namen van de RPC-parameters in de database.
    enum CodingKeys: String, CodingKey {
        case timeZone = "p_time_zone"
        case days = "p_days"
        case totalFocusMinutes = "p_total_focus_minutes"
        case xp = "p_xp"
        case streak = "p_streak"
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(timeZone, forKey: .timeZone)
        try c.encodeIfPresent(days, forKey: .days)
        try c.encodeIfPresent(totalFocusMinutes, forKey: .totalFocusMinutes)
        try c.encodeIfPresent(xp, forKey: .xp)
        try c.encodeIfPresent(streak, forKey: .streak)
    }

    /// Neemt de toegestane cijfers (`LeaderboardStats`, zie compliance-eis C-1) en laat weg wat de gebruiker
    /// niet deelt. Andere gegevens kunnen hier niet in terechtkomen: alles komt uit `LeaderboardStats`.
    static func make(from stats: LeaderboardStats, sharing: SharingSettings) -> StatsUpload {
        var upload = StatsUpload()
        if sharing.focusMinutes {
            upload.days = stats.days.map { Day(date: $0.date, focusMinutes: $0.focusMinutes) }
            upload.totalFocusMinutes = stats.totalFocusMinutes
        }
        // Focus-XP: 1 per gefocuste minuut van afgeronde blokken, zonder bonus uit Schermtijd-pogingen.
        if sharing.xp { upload.xp = stats.xp }
        if sharing.streak { upload.streak = stats.streak }
        // Tijdzone alleen als er iets gedeeld wordt (nodig om weken en maanden goed af te bakenen).
        if !upload.isEmpty { upload.timeZone = stats.timeZone }
        return upload
    }
}

/// Controles in de app, zodat je meteen ziet wat er mis is. De server controleert hetzelfde nog eens.
enum SocialValidation {
    static let usernameRange = 3...20
    static let passwordRange = 12...128
    static let reportDetailsMax = 500

    /// Kleine letters en spaties eraf; gebruikersnamen zijn niet hoofdlettergevoelig.
    static func normalizedUsername(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    static func usernameProblem(_ text: String) -> String? {
        let name = normalizedUsername(text)
        guard usernameRange.contains(name.count) else { return L("Kies een gebruikersnaam van 3 tot 20 tekens.") }
        let allowed = Set("abcdefghijklmnopqrstuvwxyz0123456789_.")
        guard name.allSatisfy({ allowed.contains($0) }) else {
            return L("Gebruik alleen letters (a–z), cijfers, punt en liggend streepje.")
        }
        if name.hasPrefix(".") || name.hasPrefix("_") || name.hasSuffix(".") || name.contains("..") {
            return L("Begin met een letter of cijfer, eindig niet op een punt en gebruik geen twee punten achter elkaar.")
        }
        return nil
    }

    /// Voor een nieuwe of gewijzigde eigen naam: vorm + woordfilter (zelfde regels als de server).
    /// Niet gebruiken bij vrienden zoeken: bestaande namen (zoals demo_lisa) moeten vindbaar blijven.
    static func newUsernameProblem(_ text: String) -> String? {
        if let problem = usernameProblem(text) { return problem }
        if UsernameFilter.problem(text) != nil { return L("Deze gebruikersnaam is niet toegestaan. Kies een andere.") }
        return nil
    }

    /// Dezelfde regels als de server (die controleert het nog eens, ook met een woordenlijst):
    /// 12-128 tekens, geen samenstellingseisen, minstens 4 verschillende tekens, niet je gebruikersnaam
    /// en geen simpele reeks zoals "123456789012" of "qwertyuiopas".
    static func passwordProblem(_ text: String, username: String = "") -> String? {
        if text.count < passwordRange.lowerBound { return L("Je wachtwoord moet minstens \(passwordRange.lowerBound) tekens hebben.") }
        if text.count > passwordRange.upperBound { return L("Je wachtwoord mag hooguit \(passwordRange.upperBound) tekens hebben.") }
        let lower = text.lowercased()
        if Set(lower).count < 4 { return L("Gebruik minstens 4 verschillende tekens.") }
        let name = normalizedUsername(username)
        if name.count >= 3, lower.contains(name) { return L("Je wachtwoord mag je gebruikersnaam niet bevatten.") }
        let compact = lower.filter { !$0.isWhitespace }
        let runs = ["abcdefghijklmnopqrstuvwxyz", "qwertyuiopasdfghjklzxcvbnm", "azertyuiopqsdfghjklmwxcvbn", "0123456789"]
        for run in runs {
            let looped = run + run + run
            let reversed = String(looped.reversed())
            if looped.contains(compact) || reversed.contains(compact) { return L("Kies iets dat minder makkelijk te raden is dan een reeks.") }
        }
        return nil
    }

    /// Uitnodigingscode: hoofdletters, zonder streepjes of spaties. Leeg als er niets bruikbaars in staat.
    static func normalizedInviteCode(_ text: String) -> String {
        let allowed = Set("23456789ABCDEFGHJKMNPQRSTUVWXYZ")
        return String(text.uppercased().filter { allowed.contains($0) })
    }

    /// Haalt de code uit een link als focusblok://invite/CODE of https://host/i/CODE.
    static func inviteCode(from url: URL) -> String? {
        let parts = url.pathComponents.filter { $0 != "/" }
        let candidate: String?
        if url.scheme == "focusblok", url.host == "invite" {
            candidate = parts.first
        } else if parts.count == 2, parts[0] == "i" {
            candidate = parts[1]
        } else {
            candidate = nil
        }
        guard let candidate else { return nil }
        let code = normalizedInviteCode(candidate)
        return code.count == 8 ? code : nil
    }
}
