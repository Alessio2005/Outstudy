import Foundation

// Gegevensmodellen voor vrienden en het leaderboard. Ze volgen docs/api-contract.md.
// Let op: hier staat bewust niets over Schermtijd, gekozen apps, taken of notities.
// Die gegevens verlaten de telefoon nooit.

/// Wat de gebruiker met vrienden deelt. Standaard staat alles uit.
///
/// XP deelt de app nooit (de server kent het veld wel): XP bevat een bonus die afhangt van het aantal pogingen
/// om een geblokkeerde app te openen, en die pogingen komen uit Family Controls. Het Apple Developer Program
/// License Agreement verbiedt het delen van zulke gegevens (zie docs/app-store-compliance.md, eis C-1).
struct SharingSettings: Codable, Equatable {
    var focusMinutes = false
    var xp = false
    var streak = false

    var sharesAnything: Bool { focusMinutes || streak }

    func shares(_ metric: LeaderboardMetric) -> Bool {
        switch metric {
        case .focusMinutes: return focusMinutes
        case .xp: return xp
        case .streak: return streak
        }
    }
}

/// Het eigen account. Het e-mailadres ziet alleen de gebruiker zelf.
struct Me: Codable, Equatable {
    var id: UUID
    var username: String
    /// Geverifieerd e-mailadres (optioneel).
    var email: String?
    /// Nieuw adres dat nog op de verificatielink wacht.
    var pendingEmail: String?
    var emailVerified: Bool?
    var hasPassword: Bool?
    var appleLinked: Bool?
    var createdAt: Date
    var timeZone: String?
    var sharing: SharingSettings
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
    var code: String
    var url: URL
    var expiresAt: Date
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

    /// Wat de app laat zien. Geen XP: zie `SharingSettings`.
    static let shown: [LeaderboardMetric] = [.focusMinutes, .streak]

    var title: String {
        switch self {
        case .focusMinutes: return "Focustijd"
        case .xp: return "XP"
        case .streak: return "Streak"
        }
    }

    /// XP en streak zijn een stand van nu, geen optelling over een periode.
    var usesPeriod: Bool { self == .focusMinutes }

    func format(_ value: Int) -> String {
        switch self {
        case .focusMinutes:
            let hours = value / 60, minutes = value % 60
            if hours == 0 { return "\(minutes) min" }
            return minutes == 0 ? "\(hours) u" : "\(hours) u \(minutes) min"
        case .xp: return "\(value) XP"
        case .streak: return value == 1 ? "1 dag" : "\(value) dagen"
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
        case .username: return "Ongepaste gebruikersnaam"
        case .cheating: return "Valsspelen met de cijfers"
        case .harassment: return "Pesten of lastigvallen"
        case .other: return "Iets anders"
        }
    }
}

/// Wat de app naar de server stuurt: alleen opgetelde cijfers, en alleen wat de gebruiker deelt.
/// Een cijfer dat niet gedeeld wordt, gaat als `null` mee.
struct StatsUpload: Encodable, Equatable {
    struct Day: Codable, Equatable {
        var date: String
        var focusMinutes: Int
    }

    var timeZone: String
    var days: [Day]?
    var totalFocusMinutes: Int?
    var xp: Int?
    var streak: Int?

    /// Zoveel dagen terug sturen we (genoeg voor een week- en een maandranglijst).
    static let dayWindow = 62

    enum CodingKeys: String, CodingKey { case timeZone, days, totalFocusMinutes, xp, streak }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(timeZone, forKey: .timeZone)
        // Expliciet null: "niet meegestuurd". Wissen gebeurt op de server zodra delen uit gaat (PATCH /me).
        if let days { try c.encode(days, forKey: .days) } else { try c.encodeNil(forKey: .days) }
        if let totalFocusMinutes { try c.encode(totalFocusMinutes, forKey: .totalFocusMinutes) } else { try c.encodeNil(forKey: .totalFocusMinutes) }
        if let xp { try c.encode(xp, forKey: .xp) } else { try c.encodeNil(forKey: .xp) }
        if let streak { try c.encode(streak, forKey: .streak) } else { try c.encodeNil(forKey: .streak) }
    }

    /// Bouwt de upload uit lokale blokken. Alleen datum en minuten per dag gaan mee; taak, vak, tijdstip,
    /// blokkeerlijst en pogingen blijven op de telefoon. XP gaat nooit mee (zie `SharingSettings`).
    /// Geef alleen afgeronde blokken mee, met minuten van FocusBloks eigen timer.
    static func make(
        sessions: [(start: Date, minutes: Int)],
        streak: Int,
        sharing: SharingSettings,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> StatsUpload {
        var upload = StatsUpload(timeZone: calendar.timeZone.identifier)
        if sharing.focusMinutes {
            let today = calendar.startOfDay(for: now)
            let first = calendar.date(byAdding: .day, value: -(dayWindow - 1), to: today) ?? today
            var perDay: [Date: Int] = [:]
            var total = 0
            for session in sessions where session.minutes > 0 {
                total += session.minutes
                let day = calendar.startOfDay(for: session.start)
                guard day >= first, day <= today else { continue }
                perDay[day, default: 0] += session.minutes
            }
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy-MM-dd"
            upload.days = perDay.keys.sorted().map { Day(date: formatter.string(from: $0), focusMinutes: min(perDay[$0] ?? 0, 1440)) }
            upload.totalFocusMinutes = max(total, upload.days?.reduce(0) { $0 + $1.focusMinutes } ?? 0)
        }
        if sharing.streak { upload.streak = max(streak, 0) }
        return upload
    }
}

/// Controles in de app, zodat je meteen ziet wat er mis is. De server controleert hetzelfde nog eens.
enum SocialValidation {
    static let usernameRange = 3...20
    static let passwordRange = 12...128
    static let emailMax = 254
    static let reportDetailsMax = 500

    /// Kleine letters en spaties eraf; gebruikersnamen zijn niet hoofdlettergevoelig.
    static func normalizedUsername(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    static func usernameProblem(_ text: String) -> String? {
        let name = normalizedUsername(text)
        guard usernameRange.contains(name.count) else { return "Kies een gebruikersnaam van 3 tot 20 tekens." }
        let allowed = Set("abcdefghijklmnopqrstuvwxyz0123456789_.")
        guard name.allSatisfy({ allowed.contains($0) }) else {
            return "Gebruik alleen letters (a–z), cijfers, punt en liggend streepje."
        }
        if name.hasPrefix(".") || name.hasPrefix("_") || name.hasSuffix(".") || name.contains("..") {
            return "Begin met een letter of cijfer, eindig niet op een punt en gebruik geen twee punten achter elkaar."
        }
        return nil
    }

    static func passwordProblem(_ text: String) -> String? {
        if text.count < passwordRange.lowerBound { return "Je wachtwoord moet minstens \(passwordRange.lowerBound) tekens hebben." }
        if text.count > passwordRange.upperBound { return "Je wachtwoord mag hooguit \(passwordRange.upperBound) tekens hebben." }
        return nil
    }

    static func emailProblem(_ text: String) -> String? {
        let email = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard email.count <= emailMax else { return "Dit e-mailadres is te lang." }
        let parts = email.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty, parts[1].contains("."),
              !parts[1].hasPrefix("."), !parts[1].hasSuffix("."), !email.contains(" ") else {
            return "Vul een geldig e-mailadres in."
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
