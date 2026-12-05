import Foundation

/// Alles wat de app met de vriendenserver kan doen. Er zijn twee uitvoeringen:
/// `HTTPSocialAPI` (de echte server) en `MockSocialAPI` (in het geheugen, voor demo's, previews en tests).
///
/// De uitvoering beheert zelf de tokens: na `register` of `login` is de gebruiker ingelogd,
/// na `logout` of `deleteAccount` niet meer.
protocol SocialAPI: AnyObject {
    /// Is er een opgeslagen sessie? Zegt niets over of de server bereikbaar is.
    func storedSession() async -> Me?

    func register(email: String, password: String, username: String) async throws -> Me
    func login(email: String, password: String) async throws -> Me
    /// Trekt het refresh token in op de server (als dat lukt) en wist de tokens op de telefoon (altijd).
    func logout() async
    func requestPasswordReset(email: String) async throws

    func me() async throws -> Me
    func updateMe(username: String?, sharing: SharingSettings?) async throws -> Me
    func changePassword(current: String, new: String) async throws
    /// Verwijdert het account en alles wat de server erover weet. Daarna is de gebruiker uitgelogd.
    func deleteAccount(password: String) async throws

    func uploadStats(_ stats: StatsUpload) async throws

    func lookup(username: String) async throws -> PublicUser
    func friends() async throws -> [Friend]
    func removeFriend(_ userID: UUID) async throws
    func friendRequests() async throws -> FriendRequests
    func sendFriendRequest(username: String) async throws -> FriendRequest
    func redeemInvite(code: String) async throws -> Friend
    func acceptRequest(_ id: UUID) async throws -> Friend
    func declineRequest(_ id: UUID) async throws
    func cancelRequest(_ id: UUID) async throws
    func createInvite() async throws -> Invite

    func blockedUsers() async throws -> [PublicUser]
    func block(_ userID: UUID) async throws
    func unblock(_ userID: UUID) async throws
    func report(_ userID: UUID, reason: ReportReason, details: String?) async throws

    func leaderboard(period: LeaderboardPeriod, metric: LeaderboardMetric) async throws -> Leaderboard
}

/// Fouten zoals de app ze aan de gebruiker uitlegt. De codes komen uit docs/api-contract.md.
enum SocialError: LocalizedError, Equatable {
    case invalidCredentials
    /// Sessie verlopen of ingetrokken: opnieuw inloggen.
    case unauthorized
    case validation(field: String?, message: String?)
    case usernameTaken
    case emailTaken
    case usernameNotAllowed
    case alreadyFriends
    case requestExists
    case notFound
    case forbidden
    case rateLimited(retryAfter: Int?)
    case offline
    case server
    case unexpectedResponse

    var errorDescription: String? {
        switch self {
        case .invalidCredentials: return "E-mailadres of wachtwoord klopt niet."
        case .unauthorized: return "Je bent uitgelogd. Log opnieuw in om je vrienden te zien."
        case let .validation(_, message): return message ?? "Controleer wat je hebt ingevuld."
        case .usernameTaken: return "Deze gebruikersnaam is al bezet."
        case .emailTaken: return "Er is al een account met dit e-mailadres. Probeer in te loggen."
        case .usernameNotAllowed: return "Deze gebruikersnaam is niet toegestaan. Kies een andere."
        case .alreadyFriends: return "Jullie zijn al vrienden."
        case .requestExists: return "Er staat al een vriendschapsverzoek open."
        case .notFound: return "Niet gevonden. Controleer de gebruikersnaam of code."
        case .forbidden: return "Dat kan niet."
        case let .rateLimited(seconds):
            if let seconds, seconds > 0 { return "Even te veel pogingen. Probeer het over \(max(seconds / 60, 1)) minuten opnieuw." }
            return "Even te veel pogingen. Probeer het later opnieuw."
        case .offline: return "Geen verbinding met internet. De rest van FocusBlok werkt gewoon."
        case .server: return "De vriendenserver doet het even niet. Probeer het later opnieuw."
        case .unexpectedResponse: return "Er ging iets mis met de verbinding. Probeer het opnieuw."
        }
    }

    /// Vertaalt een foutcode van de server.
    static func from(status: Int, code: String?, message: String?, field: String?, retryAfter: Int?) -> SocialError {
        switch code {
        case "invalid_credentials": return .invalidCredentials
        case "token_expired", "unauthorized": return .unauthorized
        case "validation_failed": return .validation(field: field, message: message)
        case "username_taken": return .usernameTaken
        case "email_taken": return .emailTaken
        case "username_not_allowed": return .usernameNotAllowed
        case "already_friends": return .alreadyFriends
        case "request_exists": return .requestExists
        case "not_found": return .notFound
        case "forbidden": return .forbidden
        case "rate_limited": return .rateLimited(retryAfter: retryAfter)
        default: break
        }
        switch status {
        case 400, 422: return .validation(field: field, message: message)
        case 401: return .unauthorized
        case 403: return .forbidden
        case 404: return .notFound
        case 429: return .rateLimited(retryAfter: retryAfter)
        case 500...599: return .server
        default: return .unexpectedResponse
        }
    }
}
