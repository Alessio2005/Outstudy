import Foundation

/// Alles wat de app met de vriendenserver kan doen. Contract: docs/supabase-contract.md (Supabase, v2).
/// Er zijn twee uitvoeringen: `SupabaseSocialAPI` (de echte server) en `MockSocialAPI` (in het geheugen,
/// voor demo's, previews en tests).
///
/// De uitvoering beheert zelf de tokens: na `register` of `login` is de gebruiker ingelogd,
/// na `logout` of `deleteAccount` niet meer.
protocol SocialAPI: AnyObject {
    /// Is er een opgeslagen sessie? Zegt niets over of de server bereikbaar is.
    func storedSession() async -> Me?

    /// Account aanmaken en meteen inloggen. Er is (nog) geen e-mailadres en dus geen wachtwoordherstel.
    func register(username: String, password: String, isAtLeast16: Bool) async throws -> Me
    func login(username: String, password: String) async throws -> Me
    /// Trekt de sessie in op de server (als dat lukt) en wist de tokens op de telefoon (altijd).
    func logout() async
    /// Inloggen met Apple of Google. Is het account nog niet gekoppeld, dan komt `SocialError.signupRequired`;
    /// stuur dezelfde referentie dan opnieuw mee met `signup` om een account te maken.
    func socialLogin(_ credential: SocialCredential, signup: SocialSignup?) async throws -> Me
    /// Uitloggen op alle apparaten, daarna ook hier.
    func logoutEverywhere() async throws

    func me() async throws -> Me
    /// Delen aan/uit. Uitzetten wist die cijfers direct op de server.
    func updateSharing(_ sharing: SharingSettings) async throws -> Me
    /// Hooguit één keer per 30 dagen.
    func changeUsername(_ username: String) async throws -> Me
    /// Stopt alle sessies; de app logt daarna zelf opnieuw in met het nieuwe wachtwoord.
    func changePassword(current: String, new: String) async throws
    /// Alles wat de server over je weet, als JSON (AVG art. 15 en 20).
    func exportData() async throws -> Data
    /// Verwijdert het account en alles wat de server erover weet. Daarna is de gebruiker uitgelogd.
    func deleteAccount(password: String) async throws
    /// Verwijdert een Apple- of Google-account. Vraagt een verse login bij dezelfde aanbieder als bevestiging;
    /// bij Apple wordt daarna de toegang van de app tot het Apple-account ingetrokken.
    func deleteAccount(confirmedWith credential: SocialCredential) async throws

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

    // MARK: Samen (studiegroepjes)

    func samen() async throws -> SamenOverview
    func createGroup(name: String, weeklyGoalMinutes: Int, shareLive: Bool) async throws -> StudyGroup
    func updateGroup(_ groupID: UUID, name: String?, weeklyGoalMinutes: Int?) async throws -> StudyGroup
    /// Alleen vrienden; zij moeten zelf accepteren.
    func inviteToGroup(_ groupID: UUID, userID: UUID) async throws -> StudyGroup
    func respondToGroupInvite(_ groupID: UUID, accept: Bool, shareLive: Bool) async throws
    /// Zonder `userID`: zelf weggaan. Met: uitnodiging intrekken of (als eigenaar) iemand verwijderen.
    func removeFromGroup(_ groupID: UUID, userID: UUID?) async throws
    func setGroupLive(_ groupID: UUID, shareLive: Bool) async throws
    /// Begin van een blok. De server bewaart alleen begin en eind, en alleen als een groepje het mag zien.
    func startStudying(minutes: Int) async throws
    func stopStudying() async throws
}

/// Fouten zoals de app ze aan de gebruiker uitlegt. De codes komen uit docs/supabase-contract.md.
enum SocialError: LocalizedError, Equatable {
    case invalidCredentials
    /// Sessie verlopen of ingetrokken: opnieuw inloggen.
    case unauthorized
    case validation(field: String?, message: String?)
    case usernameTaken
    case usernameChangeLimit
    case accountUnavailable
    /// Apple- of Google-account zonder Outstudy-account: eerst een gebruikersnaam kiezen.
    case signupRequired
    /// De server heeft inloggen met Apple of Google nog niet aan staan.
    case socialLoginUnavailable
    case usernameNotAllowed
    case usernameRequired
    case ageRequirement
    case alreadyFriends
    case requestExists
    case friendLimit
    case requestLimit
    case groupFull
    case groupLimit
    case alreadyMember
    case groupNameNotAllowed
    case payloadTooLarge
    case implausibleStats
    case appleUnavailable
    case notFound
    case forbidden
    case rateLimited(retryAfter: Int?)
    case offline
    case server
    case unexpectedResponse

    var errorDescription: String? {
        switch self {
        case .invalidCredentials: return L("Gebruikersnaam of wachtwoord klopt niet.")
        case .unauthorized: return L("Je bent uitgelogd. Log opnieuw in om je vrienden te zien.")
        case let .validation(_, message): return message ?? L("Controleer wat je hebt ingevuld.")
        case .usernameTaken: return L("Deze gebruikersnaam is al bezet.")
        case .usernameChangeLimit: return L("Je kunt je gebruikersnaam maar één keer per 30 dagen wijzigen.")
        case .accountUnavailable: return L("Dit account is geblokkeerd door de beheerder.")
        case .signupRequired: return L("Kies eerst een gebruikersnaam.")
        case .socialLoginUnavailable: return L("Inloggen met Apple of Google staat nog niet aan. Probeer het later opnieuw.")
        case .usernameNotAllowed: return L("Deze gebruikersnaam is niet toegestaan. Kies een andere.")
        case .usernameRequired: return L("Kies eerst een gebruikersnaam.")
        case .ageRequirement: return L("Een account kan vanaf 16 jaar. Jonger? Dan gebruik je Outstudy gewoon zonder account.")
        case .alreadyFriends: return L("Jullie zijn al vrienden.")
        case .requestExists: return L("Er staat al een vriendschapsverzoek open.")
        case .friendLimit: return L("Je hebt het maximum van 200 vrienden bereikt.")
        case .requestLimit: return L("Je hebt al 50 verzoeken openstaan. Wacht tot er een paar beantwoord zijn.")
        case .groupFull: return L("Een groepje heeft maximaal 4 plekken.")
        case .groupLimit: return L("Je zit al in 3 groepjes. Verlaat er eerst een.")
        case .alreadyMember: return L("Deze vriend zit al in het groepje of is al uitgenodigd.")
        case .groupNameNotAllowed: return L("Deze groepsnaam is niet toegestaan. Kies een andere.")
        case .payloadTooLarge: return L("Dat is te veel tekst in één keer.")
        case .implausibleStats: return L("Je cijfers konden niet worden bijgewerkt.")
        case .appleUnavailable: return L("Apple is even niet bereikbaar. Probeer het later opnieuw.")
        case .notFound: return L("Niet gevonden. Controleer de gebruikersnaam of code.")
        case .forbidden: return L("Dat kan niet.")
        case let .rateLimited(seconds):
            if let seconds, seconds > 0 { return L("Even te veel pogingen. Probeer het over \(max(seconds / 60, 1)) minuten opnieuw.") }
            return L("Even te veel pogingen. Probeer het later opnieuw.")
        case .offline: return L("Geen verbinding met internet. De rest van Outstudy werkt gewoon.")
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
        case "signup_required": return .signupRequired
        case "social_login_unavailable": return .socialLoginUnavailable
        case "username_not_allowed": return .usernameNotAllowed
        case "username_change_limit": return .usernameChangeLimit
        case "account_unavailable": return .accountUnavailable
        // Supabase Auth en PostgREST: verlopen of ongeldige sessie.
        case "PGRST301", "PGRST302", "PGRST303", "bad_jwt", "session_not_found", "session_expired",
             "refresh_token_not_found", "refresh_token_already_used", "user_not_found":
            return .unauthorized
        case "42501": return status == 401 ? .unauthorized : .forbidden
        case "username_required": return .usernameRequired
        case "age_requirement": return .ageRequirement
        case "already_friends": return .alreadyFriends
        case "request_exists": return .requestExists
        case "friend_limit": return .friendLimit
        case "request_limit": return .requestLimit
        case "group_full": return .groupFull
        case "group_limit": return .groupLimit
        case "already_member": return .alreadyMember
        case "name_not_allowed": return .groupNameNotAllowed
        case "payload_too_large": return .payloadTooLarge
        case "implausible_stats": return .implausibleStats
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
