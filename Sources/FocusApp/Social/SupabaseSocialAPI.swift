import Foundation

/// Praat rechtstreeks via HTTPS met het Supabase-project van Outstudy (docs/supabase-contract.md):
/// Supabase Auth voor inloggen, PostgREST-RPC's voor vrienden en cijfers, en Edge Functions voor registreren,
/// wachtwoord wijzigen en account verwijderen. Geen extra SDK nodig.
///
/// Veiligheid:
/// - Alleen HTTPS (App Transport Security zonder uitzonderingen; `SocialConfig` weigert http).
/// - Alleen de publishable key gaat mee (`apikey`-header); `SocialConfig` weigert secret/service-role-sleutels.
/// - Minimaal TLS 1.2, geen cookies, geen cache op schijf (ephemeral sessie).
/// - Tokens staan in de Keychain (`TokenStore`); het wachtwoord wordt nergens bewaard.
/// - Verlopen access token: één keer verversen met het refresh token, dan het verzoek opnieuw.
final class SupabaseSocialAPI: SocialAPI {
    private let projectURL: URL
    private let publishableKey: String
    private let session: URLSession
    private let tokens: TokenStore
    private let gate = RefreshGate()

    /// Supabase Auth kent alleen e-mailadressen; de server maakt per account een intern adres.
    /// De gebruiker ziet dat nooit.
    static let loginDomain = "users.focusblok.invalid"

    init(projectURL: URL, publishableKey: String, tokens: TokenStore, session: URLSession? = nil) {
        self.projectURL = projectURL
        self.publishableKey = publishableKey
        self.tokens = tokens
        self.session = session ?? SupabaseSocialAPI.makeSession()
    }

    static func makeSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.tlsMinimumSupportedProtocolVersion = .TLSv12
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 40
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: config)
    }

    // MARK: Account

    func storedSession() async -> Me? { tokens.load()?.me }

    func register(username: String, password: String, isAtLeast16: Bool) async throws -> Me {
        struct Body: Encodable {
            var username, password: String
            var isAtLeast16: Bool
            var acceptedPrivacyVersion: String
        }
        struct Response: Decodable { var userId: UUID; var username: String; var loginEmail: String }
        let body = Body(username: username, password: password, isAtLeast16: isAtLeast16,
                        acceptedPrivacyVersion: SocialConfig.privacyVersion)
        let created: Response = try await send("POST", "functions/v1/register", body: body, auth: false)
        return try await signIn(email: created.loginEmail, password: password, fallbackID: created.userId, username: created.username)
    }

    func login(username: String, password: String) async throws -> Me {
        // Stap 1: intern adres opvragen. Voor een onbekende naam komt er ook een (nep)adres terug,
        // zodat niemand kan uitzoeken welke namen bestaan.
        let email: String = try await rpc("resolve_login", ["p_username": username], auth: false)
        return try await signIn(email: email, password: password, fallbackID: nil, username: username)
    }

    func socialLogin(_ credential: SocialCredential, signup: SocialSignup?) async throws -> Me {
        struct Body: Encodable {
            var provider: String
            var idToken, nonce: String
            var authorizationCode: String?
            var username: String?
            var isAtLeast16: Bool?
            var acceptedPrivacyVersion: String?
        }
        let body = Body(provider: credential.provider.rawValue, idToken: credential.idToken, nonce: credential.nonce,
                        authorizationCode: credential.authorizationCode,
                        username: signup?.username, isAtLeast16: signup?.isAtLeast16,
                        acceptedPrivacyVersion: signup == nil ? nil : SocialConfig.privacyVersion)
        let data = try await perform("POST", "functions/v1/social-login", body: Self.encoder.encode(body), auth: false)
        return try await finishSignIn(Self.decode(TokenResponse.self, from: data), fallbackID: nil, username: signup?.username)
    }

    func logout() async {
        if tokens.load() != nil {
            // Lukt dit niet (geen netwerk), dan verloopt de sessie vanzelf op de server.
            _ = try? await perform("POST", "auth/v1/logout", query: [URLQueryItem(name: "scope", value: "local")], retry: false)
        }
        tokens.clear()
    }

    func logoutEverywhere() async throws {
        try await perform("POST", "auth/v1/logout", query: [URLQueryItem(name: "scope", value: "global")])
        tokens.clear()
    }

    func me() async throws -> Me {
        let me: Me = try await rpc("get_me")
        remember(me)
        return me
    }

    func updateSharing(_ sharing: SharingSettings) async throws -> Me {
        guard let id = tokens.load()?.me.id else { throw SocialError.unauthorized }
        struct Body: Encodable {
            var share_focus_minutes: Bool
            var share_xp: Bool
            var share_streak: Bool
        }
        let body = Body(share_focus_minutes: sharing.focusMinutes, share_xp: sharing.xp, share_streak: sharing.streak)
        try await perform("PATCH", "rest/v1/account_settings",
                          query: [URLQueryItem(name: "user_id", value: "eq.\(Self.path(id))")],
                          body: Self.encoder.encode(body), extraHeaders: ["Prefer": "return=minimal"])
        return try await me()
    }

    func changeUsername(_ username: String) async throws -> Me {
        let me: Me = try await rpc("change_username", ["p_username": username])
        remember(me)
        return me
    }

    func changePassword(current: String, new: String) async throws {
        guard let id = tokens.load()?.me.id else { throw SocialError.unauthorized }
        try await perform("POST", "functions/v1/change-password",
                          body: Self.encoder.encode(["currentPassword": current, "newPassword": new]))
        // De server stopt alle sessies, ook deze. Meteen opnieuw inloggen met het nieuwe wachtwoord.
        tokens.clear()
        _ = try await signIn(email: Self.loginEmail(for: id), password: new, fallbackID: id, username: nil)
    }

    func exportData() async throws -> Data {
        try await perform("POST", "rest/v1/rpc/export_my_data", body: Data("{}".utf8))
    }

    func deleteAccount(password: String) async throws {
        try await perform("POST", "functions/v1/delete-account", body: Self.encoder.encode(["password": password]))
        tokens.clear()
    }

    func deleteAccount(confirmedWith credential: SocialCredential) async throws {
        struct Body: Encodable { var provider: String; var idToken: String; var nonce: String }
        try await perform("POST", "functions/v1/delete-account",
                          body: Self.encoder.encode(Body(provider: credential.provider.rawValue,
                                                         idToken: credential.idToken, nonce: credential.nonce)))
        tokens.clear()
    }

    func uploadStats(_ stats: StatsUpload) async throws {
        try await perform("POST", "rest/v1/rpc/upload_stats", body: Self.encoder.encode(stats))
    }

    // MARK: Vrienden

    func lookup(username: String) async throws -> PublicUser {
        try await rpc("lookup_user", ["p_username": username])
    }

    func friends() async throws -> [Friend] {
        struct Response: Decodable { var friends: [Friend] }
        let response: Response = try await rpc("get_friends")
        return response.friends
    }

    func removeFriend(_ userID: UUID) async throws {
        try await rpcVoid("remove_friend", ["p_user_id": Self.path(userID)])
    }

    func friendRequests() async throws -> FriendRequests {
        try await rpc("get_friend_requests")
    }

    private struct SendResponse: Decodable {
        var status: String
        var request: FriendRequest?
        var friend: Friend?
    }

    func sendFriendRequest(username: String) async throws -> FriendRequestResult {
        let response: SendResponse = try await rpc("send_friend_request", ["p_username": username])
        if let friend = response.friend { return .friends(friend) }
        if let request = response.request { return .requested(request) }
        throw SocialError.unexpectedResponse
    }

    func redeemInvite(code: String) async throws -> Friend {
        let response: SendResponse = try await rpc("send_friend_request", ["p_invite_code": code])
        guard let friend = response.friend else { throw SocialError.unexpectedResponse }
        return friend
    }

    func acceptRequest(_ id: UUID) async throws -> Friend {
        try await rpc("accept_friend_request", ["p_request_id": Self.path(id)])
    }

    func declineRequest(_ id: UUID) async throws {
        try await rpcVoid("delete_friend_request", ["p_request_id": Self.path(id)])
    }

    func cancelRequest(_ id: UUID) async throws {
        try await rpcVoid("delete_friend_request", ["p_request_id": Self.path(id)])
    }

    func createInvite() async throws -> Invite {
        try await rpc("create_invite")
    }

    // MARK: Blokkeren en melden

    func blockedUsers() async throws -> [PublicUser] {
        struct Response: Decodable { var blocked: [PublicUser] }
        let response: Response = try await rpc("get_blocks")
        return response.blocked
    }

    func block(_ userID: UUID) async throws {
        try await rpcVoid("block_user", ["p_user_id": Self.path(userID)])
    }

    func unblock(_ userID: UUID) async throws {
        try await rpcVoid("unblock_user", ["p_user_id": Self.path(userID)])
    }

    func report(_ userID: UUID, reason: ReportReason, details: String?) async throws {
        var body = ["p_user_id": Self.path(userID), "p_reason": reason.rawValue]
        if let details { body["p_details"] = details }
        try await rpcVoid("report_user", body)
    }

    // MARK: Leaderboard

    func leaderboard(period: LeaderboardPeriod, metric: LeaderboardMetric) async throws -> Leaderboard {
        try await rpc("get_leaderboard", ["p_period": period.rawValue, "p_metric": metric.rawValue])
    }

    // MARK: Inloggen en tokens

    static func loginEmail(for id: UUID) -> String { "\(path(id))@\(loginDomain)" }

    private struct TokenResponse: Decodable {
        struct User: Decodable { var id: UUID }
        var access_token: String
        var refresh_token: String
        var user: User?
    }

    private func signIn(email: String, password: String, fallbackID: UUID?, username: String?) async throws -> Me {
        let data = try await perform("POST", "auth/v1/token", query: [URLQueryItem(name: "grant_type", value: "password")],
                                     body: Self.encoder.encode(["email": email, "password": password]), auth: false)
        return try await finishSignIn(Self.decode(TokenResponse.self, from: data), fallbackID: fallbackID, username: username)
    }

    private func finishSignIn(_ token: TokenResponse, fallbackID: UUID?, username: String?) async throws -> Me {
        guard let id = token.user?.id ?? fallbackID else { throw SocialError.unexpectedResponse }
        // Eerst de tokens bewaren (met een voorlopig profiel), dan het echte profiel ophalen.
        let placeholder = tokens.load()?.me ?? Me(id: id, username: username ?? "", createdAt: Date(), sharing: SharingSettings())
        try tokens.save(StoredSession(accessToken: token.access_token, refreshToken: token.refresh_token, me: placeholder))
        do {
            return try await me()
        } catch {
            tokens.clear()
            throw error
        }
    }

    private func remember(_ me: Me) {
        guard var current = tokens.load() else { return }
        current.me = me
        try? tokens.save(current)
    }

    /// Ververst de tokens. Lopen er meerdere verzoeken tegelijk tegen een verlopen token aan,
    /// dan ververst er maar één (refresh tokens zijn eenmalig bruikbaar).
    private func refresh(after failedAccessToken: String) async throws {
        try await gate.run { [self] in
            guard let current = tokens.load() else { throw SocialError.unauthorized }
            if current.accessToken != failedAccessToken { return }
            let data: Data
            do {
                data = try await perform("POST", "auth/v1/token", query: [URLQueryItem(name: "grant_type", value: "refresh_token")],
                                         body: Self.encoder.encode(["refresh_token": current.refreshToken]),
                                         auth: false, retry: false)
            } catch let error as SocialError where Self.refreshRejected(by: error) {
                // Refresh token ingetrokken, verlopen of al gebruikt: opnieuw inloggen.
                tokens.clear()
                throw SocialError.unauthorized
            }
            let token = try Self.decode(TokenResponse.self, from: data)
            try tokens.save(StoredSession(accessToken: token.access_token, refreshToken: token.refresh_token, me: current.me))
        }
    }

    /// Alleen een echte afwijzing van het refresh token (ongeldig, ingetrokken, al gebruikt, account geblokkeerd)
    /// logt de gebruiker uit. Een tijdelijke fout (te veel verzoeken, onverwacht antwoord, geen verbinding,
    /// serverstoring) laat de sessie staan, zodat het token bij de volgende poging nog bruikbaar is.
    static func refreshRejected(by error: SocialError) -> Bool {
        switch error {
        case .unauthorized, .invalidCredentials, .accountUnavailable, .validation, .forbidden: return true
        default: return false
        }
    }

    // MARK: Verzoeken

    private func rpc<T: Decodable>(_ name: String, _ params: [String: String] = [:], auth: Bool = true) async throws -> T {
        let data = try await perform("POST", "rest/v1/rpc/\(name)", body: Self.encoder.encode(params), auth: auth)
        return try Self.decode(T.self, from: data)
    }

    private func rpcVoid(_ name: String, _ params: [String: String] = [:]) async throws {
        try await perform("POST", "rest/v1/rpc/\(name)", body: Self.encoder.encode(params))
    }

    private func send<T: Decodable>(_ method: String, _ path: String, body: some Encodable, auth: Bool = true) async throws -> T {
        let data = try await perform(method, path, body: Self.encoder.encode(body), auth: auth)
        return try Self.decode(T.self, from: data)
    }

    @discardableResult
    private func perform(_ method: String, _ path: String, query: [URLQueryItem] = [], body: Data? = nil,
                         auth: Bool = true, retry: Bool = true, extraHeaders: [String: String] = [:]) async throws -> Data {
        var components = URLComponents(url: projectURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)
        if !query.isEmpty { components?.queryItems = query }
        guard let url = components?.url else { throw SocialError.unexpectedResponse }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("nl", forHTTPHeaderField: "Accept-Language")
        request.setValue(SocialConfig.clientVersion, forHTTPHeaderField: "X-Client-Info")
        for (name, value) in extraHeaders { request.setValue(value, forHTTPHeaderField: name) }
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        var usedAccessToken: String?
        if auth {
            guard let current = tokens.load() else { throw SocialError.unauthorized }
            usedAccessToken = current.accessToken
            request.setValue("Bearer \(current.accessToken)", forHTTPHeaderField: "Authorization")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError {
            switch error.code {
            case .notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotFindHost,
                 .cannotConnectToHost, .dataNotAllowed, .internationalRoamingOff:
                throw SocialError.offline
            default:
                throw SocialError.unexpectedResponse
            }
        }
        guard let http = response as? HTTPURLResponse else { throw SocialError.unexpectedResponse }
        if (200..<300).contains(http.statusCode) { return data }

        let error = Self.error(from: http, data: data)
        if http.statusCode == 401, auth, retry, let usedAccessToken, error == .unauthorized {
            try await refresh(after: usedAccessToken)
            return try await perform(method, path, query: query, body: body, auth: auth, retry: false, extraHeaders: extraHeaders)
        }
        if error == .unauthorized, auth {
            // Ook na verversen geweigerd: sessie is ongeldig.
            tokens.clear()
        }
        throw error
    }

    /// Leest de fout van PostgREST/Edge Functions (`{code, message, field?}`) of Supabase Auth
    /// (`{code: 400, error_code, msg}`).
    static func error(from response: HTTPURLResponse, data: Data) -> SocialError {
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        let code = (json["error_code"] as? String) ?? (json["code"] as? String)
        let message = (json["message"] as? String) ?? (json["msg"] as? String)
        let retryAfter = response.value(forHTTPHeaderField: "Retry-After").flatMap { Int($0) }
        return SocialError.from(status: response.statusCode, code: code, message: message,
                                field: json["field"] as? String, retryAfter: retryAfter)
    }

    // MARK: JSON

    static func path(_ id: UUID) -> String { id.uuidString.lowercased() }

    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    /// Supabase geeft tijdstippen met microseconden en offset (`2026-12-05T18:41:03.285302+00:00`).
    static func parseDate(_ text: String) -> Date? {
        var trimmed = text
        // Breuk van seconden inkorten tot milliseconden; ISO8601DateFormatter kan niet altijd meer aan.
        if let dot = text.firstIndex(of: ".") {
            let afterDot = text[text.index(after: dot)...]
            let digits = afterDot.prefix { $0.isNumber }
            let rest = afterDot.dropFirst(digits.count)
            trimmed = String(text[..<dot]) + "." + String(digits.prefix(3)).padding(toLength: 3, withPad: "0", startingAt: 0) + rest
        }
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return withFraction.date(from: trimmed) ?? ISO8601DateFormatter().date(from: trimmed)
    }

    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            if let date = parseDate(text) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Ongeldige datum: \(text)"))
        }
        return d
    }()

    private static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try decoder.decode(type, from: data)
        } catch {
            throw SocialError.unexpectedResponse
        }
    }
}

/// Zorgt dat er maar één token-verversing tegelijk loopt.
private actor RefreshGate {
    private var running: Task<Void, Error>?

    func run(_ operation: @escaping () async throws -> Void) async throws {
        if let running { return try await running.value }
        let task = Task { try await operation() }
        running = task
        defer { running = nil }
        try await task.value
    }
}

// MARK: - Samen (studiegroepjes)

extension SupabaseSocialAPI {
    /// RPC met parameters van verschillende typen (getallen, booleans), die `rpc(_:_:)` niet aankan.
    private func call<T: Decodable>(_ name: String, _ body: some Encodable) async throws -> T {
        let data = try await perform("POST", "rest/v1/rpc/\(name)", body: Self.encoder.encode(body))
        return try Self.decode(T.self, from: data)
    }

    private func callVoid(_ name: String, _ body: some Encodable) async throws {
        try await perform("POST", "rest/v1/rpc/\(name)", body: Self.encoder.encode(body))
    }

    func samen() async throws -> SamenOverview {
        try await rpc("get_samen")
    }

    func createGroup(name: String, weeklyGoalMinutes: Int, shareLive: Bool) async throws -> StudyGroup {
        struct Body: Encodable { var p_name: String; var p_weekly_goal_minutes: Int; var p_share_live: Bool }
        return try await call("create_study_group",
                              Body(p_name: name, p_weekly_goal_minutes: weeklyGoalMinutes, p_share_live: shareLive))
    }

    func updateGroup(_ groupID: UUID, name: String?, weeklyGoalMinutes: Int?) async throws -> StudyGroup {
        struct Body: Encodable { var p_group_id: String; var p_name: String?; var p_weekly_goal_minutes: Int? }
        return try await call("update_study_group",
                              Body(p_group_id: Self.path(groupID), p_name: name, p_weekly_goal_minutes: weeklyGoalMinutes))
    }

    func inviteToGroup(_ groupID: UUID, userID: UUID) async throws -> StudyGroup {
        try await rpc("invite_to_study_group", ["p_group_id": Self.path(groupID), "p_user_id": Self.path(userID)])
    }

    func respondToGroupInvite(_ groupID: UUID, accept: Bool, shareLive: Bool) async throws {
        struct Body: Encodable { var p_group_id: String; var p_accept: Bool; var p_share_live: Bool }
        try await callVoid("respond_study_group_invite",
                           Body(p_group_id: Self.path(groupID), p_accept: accept, p_share_live: shareLive))
    }

    func removeFromGroup(_ groupID: UUID, userID: UUID?) async throws {
        var body = ["p_group_id": Self.path(groupID)]
        if let userID { body["p_user_id"] = Self.path(userID) }
        try await rpcVoid("remove_from_study_group", body)
    }

    func setGroupLive(_ groupID: UUID, shareLive: Bool) async throws {
        struct Body: Encodable { var p_group_id: String; var p_share_live: Bool }
        try await callVoid("set_study_group_live", Body(p_group_id: Self.path(groupID), p_share_live: shareLive))
    }

    func startStudying(minutes: Int) async throws {
        struct Body: Encodable { var p_minutes: Int }
        try await callVoid("set_studying", Body(p_minutes: min(max(minutes, 1), 240)))
    }

    func stopStudying() async throws {
        try await rpcVoid("stop_studying")
    }
}
