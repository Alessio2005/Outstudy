import Foundation

/// Alles wat de app met de vriendenserver kan doen. Contract: /mnt/project-files/backend/api-contract-v1.md
/// (kopie in docs/api-contract.md). Er zijn twee uitvoeringen:
/// `HTTPSocialAPI` (de echte server) en `MockSocialAPI` (in het geheugen, voor demo's, previews en tests).
///
/// De uitvoering beheert zelf de tokens: na `register` of `login` is de gebruiker ingelogd,
/// na `logout` of `deleteAccount` niet meer.
protocol SocialAPI: AnyObject {
    /// Is er een opgeslagen sessie? Zegt niets over of de server bereikbaar is.
    func storedSession() async -> Me?

    /// E-mail is optioneel; een opgegeven adres wordt pas gekoppeld na de verificatielink.
    func register(username: String, password: String, email: String?, isAtLeast16: Bool) async throws -> Me
    /// Inloggen met e-mailadres of gebruikersnaam.
    func login(identifier: String, password: String) async throws -> Me
    /// Trekt het refresh token in op de server (als dat lukt) en wist de tokens op de telefoon (altijd).
    func logout() async
    /// Uitloggen op alle apparaten, daarna ook hier.
    func logoutEverywhere() async throws
    func requestPasswordReset(email: String) async throws
    func resendEmailVerification() async throws

    func me() async throws -> Me
    func updateMe(username: String?, email: String?, sharing: SharingSettings?) async throws -> Me
    /// Trekt alle sessies in; dit apparaat krijgt nieuwe tokens.
    func changePassword(current: String, new: String) async throws
    /// Alles wat de server over je weet, als JSON (AVG art. 15 en 20).
    func exportData() async throws -> Data
    /// Verwijdert het account en alles wat de server erover weet. Daarna is de gebruiker uitgelogd.
    func deleteAccount(password: String) async throws

    func uploadStats(_ stats: StatsUpload) async throws

    func lookup(username: String) async throws -> PublicUser
    func friends() async throws -> [Friend]
    func removeFriend(_ userID: UUID) async throws
    func friendRequests() async throws -> FriendRequests
    func sendFriendRequest(username: String) async throws -> FriendRequestResult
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
    case usernameNotAllowed
    case usernameRequired
    case ageRequirement
    case alreadyFriends
    case requestExists
    case friendLimit
    case requestLimit
    case payloadTooLarge
    case appleUnavailable
    case notFound
    case forbidden
    case rateLimited(retryAfter: Int?)
    case offline
    case server
    case unexpectedResponse

    var errorDescription: String? {
        switch self {
        case .invalidCredentials: return L("E-mailadres of wachtwoord klopt niet.")
        case .unauthorized: return L("Je bent uitgelogd. Log opnieuw in om je vrienden te zien.")
        case let .validation(_, message): return message ?? L("Controleer wat je hebt ingevuld.")
        case .usernameTaken: return L("Deze gebruikersnaam is al bezet.")
        case .usernameNotAllowed: return L("Deze gebruikersnaam is niet toegestaan. Kies een andere.")
        case .usernameRequired: return L("Kies eerst een gebruikersnaam.")
        case .ageRequirement: return L("Een account kan vanaf 16 jaar. Jonger? Dan gebruik je FocusBlok gewoon zonder account.")
        case .alreadyFriends: return L("Jullie zijn al vrienden.")
        case .requestExists: return L("Er staat al een vriendschapsverzoek open.")
        case .friendLimit: return L("Je hebt het maximum van 200 vrienden bereikt.")
        case .requestLimit: return L("Je hebt al 50 verzoeken openstaan. Wacht tot er een paar beantwoord zijn.")
        case .payloadTooLarge: return L("Dat is te veel tekst in één keer.")
        case .appleUnavailable: return L("Apple is even niet bereikbaar. Probeer het later opnieuw.")
        case .notFound: return L("Niet gevonden. Controleer de gebruikersnaam of code.")
        case .forbidden: return L("Dat kan niet.")
        case let .rateLimited(seconds):
            if let seconds, seconds > 0 { return L("Even te veel pogingen. Probeer het over \(max(seconds / 60, 1)) minuten opnieuw.") }
            return L("Even te veel pogingen. Probeer het later opnieuw.")
        case .offline: return L("Geen verbinding met internet. De rest van FocusBlok werkt gewoon.")
        case .server: return L("De vriendenserver doet het even niet. Probeer het later opnieuw.")
        case .unexpectedResponse: return L("Er ging iets mis met de verbinding. Probeer het opnieuw.")
        }
    }

    /// Vertaalt een foutcode van de server.
    static func from(status: Int, code: String?, message: String?, field: String?, retryAfter: Int?) -> SocialError {
        switch code {
        case "invalid_credentials": return .invalidCredentials
        case "token_expired", "unauthorized": return .unauthorized
        case "validation_failed": return .validation(field: field, message: message)
        case "username_taken": return .usernameTaken
        case "username_not_allowed": return .usernameNotAllowed
        case "username_required": return .usernameRequired
        case "age_requirement": return .ageRequirement
        case "already_friends": return .alreadyFriends
        case "request_exists": return .requestExists
        case "friend_limit": return .friendLimit
        case "request_limit": return .requestLimit
        case "payload_too_large": return .payloadTooLarge
        case "apple_unavailable": return .appleUnavailable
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
        case 413: return .payloadTooLarge
        case 429: return .rateLimited(retryAfter: retryAfter)
        case 500...599: return .server
        default: return .unexpectedResponse
        }
    }
}
