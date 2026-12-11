import Foundation

/// Laatst bekende vriendengegevens op de telefoon, zodat de ranglijst en vriendenlijst meteen
/// verschijnen bij het openen van de app (stale-while-revalidate) en niet elke keer opnieuw
/// van de server hoeven te komen.
///
/// - Alleen wat de server de gebruiker toch al toont: eigen account, vrienden (gebruikersnamen),
///   open verzoeken en ranglijsten. Geen wachtwoorden of tokens (die staan in de sleutelhanger).
/// - In de Caches-map: gaat niet mee in een back-up en iOS mag hem opruimen.
/// - Gekoppeld aan één account: bij uitloggen, account verwijderen of een andere gebruiker wordt
///   hij gewist of genegeerd.
struct SocialSnapshot: Codable, Equatable {
    /// Verhoog bij een wijziging in het formaat; een oude cache wordt dan genegeerd.
    static let currentVersion = 1

    var version = SocialSnapshot.currentVersion
    var userID: UUID
    var me: Me
    var friends: [Friend] = []
    var requests = FriendRequests()
    var boards: [String: CachedBoard] = [:]
    var savedAt = Date()
}

struct CachedBoard: Codable, Equatable {
    var board: Leaderboard
    var fetchedAt: Date
}

enum LeaderboardKey {
    static func make(_ period: LeaderboardPeriod, _ metric: LeaderboardMetric) -> String {
        // Bij XP en streak maakt de periode niet uit: één cache-regel voor alle periodes.
        metric.usesPeriod ? "\(metric.rawValue).\(period.rawValue)" : metric.rawValue
    }
}

protocol SocialCaching {
    func load() -> SocialSnapshot?
    func save(_ snapshot: SocialSnapshot)
    func clear()
}

/// Bestand in de Caches-map, beschermd tot de eerste ontgrendeling (zoals de rest van de app).
final class SocialFileCache: SocialCaching {
    private let url: URL

    init(url: URL? = nil) {
        self.url = url ?? FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("social-cache.json")
    }

    func load() -> SocialSnapshot? {
        guard let data = try? Data(contentsOf: url),
              let snapshot = try? Self.decoder.decode(SocialSnapshot.self, from: data),
              snapshot.version == SocialSnapshot.currentVersion else { return nil }
        return snapshot
    }

    func save(_ snapshot: SocialSnapshot) {
        guard let data = try? Self.encoder.encode(snapshot) else { return }
        try? LocalFiles.write(data, to: url)
    }

    func clear() {
        try? FileManager.default.removeItem(at: url)
    }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()
}

/// Voor tests en previews: alleen in het geheugen.
final class MemorySocialCache: SocialCaching {
    var snapshot: SocialSnapshot?
    init(_ snapshot: SocialSnapshot? = nil) { self.snapshot = snapshot }
    func load() -> SocialSnapshot? { snapshot }
    func save(_ snapshot: SocialSnapshot) { self.snapshot = snapshot }
    func clear() { snapshot = nil }
}
