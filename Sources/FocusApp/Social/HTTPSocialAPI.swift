import Foundation

/// Praat met de echte vriendenserver volgens docs/api-contract.md.
///
/// Veiligheid:
/// - Alleen HTTPS (App Transport Security staat aan zonder uitzonderingen; `SocialConfig` weigert http).
/// - Minimaal TLS 1.2, geen cookies, geen cache op schijf (ephemeral sessie).
/// - Tokens staan in de Keychain (`TokenStore`); het wachtwoord wordt nergens bewaard.
/// - Verlopen access token: één keer verversen met het refresh token, dan het verzoek opnieuw.
final class HTTPSocialAPI: SocialAPI {
    private let baseURL: URL
    private let session: URLSession
    private let tokens: TokenStore
    private let gate = RefreshGate()

    init(baseURL: URL, tokens: TokenStore, session: URLSession? = nil) {
        self.baseURL = baseURL
        self.tokens = tokens
        self.session = session ?? HTTPSocialAPI.makeSession()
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

    func register(username: String, password: String, email: String?, isAtLeast16: Bool) async throws -> Me {
        struct Body: Encodable {
            var username, password: String
            var email: String?
            var acceptedPrivacyVersion: String
            var isAtLeast16: Bool
        }
        let body = Body(username: username, password: password, email: email,
                        acceptedPrivacyVersion: SocialConfig.privacyVersion, isAtLeast16: isAtLeast16)
        let response: AuthResponse = try await send("POST", "auth/register", body: body, auth: false)
        try store(response)
        return response.user
    }

    func login(identifier: String, password: String) async throws -> Me {
        // Het veld heet "email" maar de server accepteert daarin ook een gebruikersnaam.
        struct Body: Encodable { var email, password: String }
        let response: AuthResponse = try await send("POST", "auth/login", body: Body(email: identifier, password: password), auth: false)
        try store(response)
        return response.user
    }

    func logoutEverywhere() async throws {
        try await sendEmpty("POST", "auth/logout-all")
        tokens.clear()
    }

    func resendEmailVerification() async throws {
        try await sendEmpty("POST", "auth/email/resend")
    }

    func exportData() async throws -> Data {
        try await perform("GET", "me/export")
    }

    func logout() async {
        if let current = tokens.load() {
            // Lukt dit niet (geen netwerk), dan verloopt het refresh token vanzelf op de server.
            _ = try? await perform("POST", "auth/logout", body: try? Self.encoder.encode(["refreshToken": current.refreshToken]), auth: false)
        }
        tokens.clear()
    }

    func requestPasswordReset(email: String) async throws {
        try await sendEmpty("POST", "auth/password-reset", body: ["email": email], auth: false)
    }

    func me() async throws -> Me {
        let me: Me = try await send("GET", "me")
        remember(me)
        return me
    }

    func updateMe(username: String?, email: String?, sharing: SharingSettings?) async throws -> Me {
        // Velden die nil zijn, worden weggelaten: alleen wat de gebruiker aanpaste gaat mee.
        struct Body: Encodable { var username: String?; var email: String?; var sharing: SharingSettings? }
        let me: Me = try await send("PATCH", "me", body: Body(username: username, email: email, sharing: sharing))
        remember(me)
        return me
    }

    func changePassword(current: String, new: String) async throws {
        // Alle sessies worden ingetrokken; dit apparaat krijgt meteen nieuwe tokens.
        let response: AuthResponse = try await send("POST", "me/password", body: ["currentPassword": current, "newPassword": new])
        try store(response)
    }

    func deleteAccount(password: String) async throws {
        try await sendEmpty("DELETE", "me", body: ["password": password])
        tokens.clear()
    }

    func uploadStats(_ stats: StatsUpload) async throws {
        try await sendEmpty("PUT", "me/stats", body: stats)
    }

    // MARK: Vrienden

    func lookup(username: String) async throws -> PublicUser {
        try await send("GET", "users/lookup", query: [URLQueryItem(name: "username", value: username)])
    }

    func friends() async throws -> [Friend] {
        struct Response: Decodable { var friends: [Friend] }
        let response: Response = try await send("GET", "friends")
        return response.friends
    }

    func removeFriend(_ userID: UUID) async throws {
        try await sendEmpty("DELETE", "friends/\(Self.path(userID))")
    }

    func friendRequests() async throws -> FriendRequests {
        try await send("GET", "friends/requests")
    }

    func sendFriendRequest(username: String) async throws -> FriendRequestResult {
        // 201 = open verzoek; 200 = jullie zijn meteen vrienden (de ander had jou al een verzoek gestuurd).
        let data = try await perform("POST", "friends/requests", body: Self.encoder.encode(["username": username]))
        if let request = try? Self.decoder.decode(FriendRequest.self, from: data) { return .requested(request) }
        return .friends(try Self.decode(Friend.self, from: data))
    }

    func redeemInvite(code: String) async throws -> Friend {
        try await send("POST", "friends/requests", body: ["inviteCode": code])
    }

    func acceptRequest(_ id: UUID) async throws -> Friend {
        try await send("POST", "friends/requests/\(Self.path(id))/accept")
    }

    func declineRequest(_ id: UUID) async throws {
        try await sendEmpty("POST", "friends/requests/\(Self.path(id))/decline")
    }

    func cancelRequest(_ id: UUID) async throws {
        try await sendEmpty("DELETE", "friends/requests/\(Self.path(id))")
    }

    func createInvite() async throws -> Invite {
        try await send("POST", "me/invite")
    }

    // MARK: Blokkeren en rapporteren

    func blockedUsers() async throws -> [PublicUser] {
        struct Response: Decodable { var blocked: [PublicUser] }
        let response: Response = try await send("GET", "blocks")
        return response.blocked
    }

    func block(_ userID: UUID) async throws {
        try await sendEmpty("POST", "blocks", body: ["userId": Self.path(userID)])
    }

    func unblock(_ userID: UUID) async throws {
        try await sendEmpty("DELETE", "blocks/\(Self.path(userID))")
    }

    func report(_ userID: UUID, reason: ReportReason, details: String?) async throws {
        struct Body: Encodable { var userId: String; var reason: ReportReason; var details: String? }
        try await sendEmpty("POST", "reports", body: Body(userId: Self.path(userID), reason: reason, details: details))
    }

    // MARK: Leaderboard

    func leaderboard(period: LeaderboardPeriod, metric: LeaderboardMetric) async throws -> Leaderboard {
        try await send("GET", "leaderboard", query: [
            URLQueryItem(name: "period", value: period.rawValue),
            URLQueryItem(name: "metric", value: metric.rawValue),
        ])
    }

    // MARK: Tokens

    private struct AuthResponse: Decodable {
        var accessToken: String
        var refreshToken: String
        var user: Me
    }

    private func store(_ response: AuthResponse) throws {
        try tokens.save(StoredSession(accessToken: response.accessToken, refreshToken: response.refreshToken, me: response.user))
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
            // Een ander verzoek heeft al ververst.
            if current.accessToken != failedAccessToken { return }
            do {
                let data = try await perform("POST", "auth/refresh", body: Self.encoder.encode(["refreshToken": current.refreshToken]), auth: false, retry: false)
                let response = try Self.decode(AuthResponse.self, from: data)
                try store(response)
            } catch SocialError.unauthorized {
                tokens.clear()
                throw SocialError.unauthorized
            } catch SocialError.invalidCredentials {
                tokens.clear()
                throw SocialError.unauthorized
            }
        }
    }

    // MARK: Verzoeken

    private func send<T: Decodable>(_ method: String, _ path: String, query: [URLQueryItem] = [], body: (any Encodable)? = nil, auth: Bool = true) async throws -> T {
        let data = try await perform(method, path, query: query, body: body.map { try Self.encoder.encode($0) }, auth: auth)
        return try Self.decode(T.self, from: data)
    }

    private func sendEmpty(_ method: String, _ path: String, body: (any Encodable)? = nil, auth: Bool = true) async throws {
        _ = try await perform(method, path, body: body.map { try Self.encoder.encode($0) }, auth: auth)
    }

    @discardableResult
    private func perform(_ method: String, _ path: String, query: [URLQueryItem] = [], body: Data? = nil, auth: Bool = true, retry: Bool = true) async throws -> Data {
        var components = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)
        if !query.isEmpty { components?.queryItems = query }
        guard let url = components?.url else { throw SocialError.unexpectedResponse }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("nl", forHTTPHeaderField: "Accept-Language")
        request.setValue(SocialConfig.clientVersion, forHTTPHeaderField: "X-Client-Version")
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
        if http.statusCode == 401, auth, retry, let usedAccessToken, error != .invalidCredentials {
            try await refresh(after: usedAccessToken)
            return try await perform(method, path, query: query, body: body, auth: auth, retry: false)
        }
        if http.statusCode == 401, auth {
            // Ook na verversen geweigerd: sessie is ongeldig.
            tokens.clear()
        }
        throw error
    }

    private struct ErrorEnvelope: Decodable {
        struct Body: Decodable { var code: String?; var message: String?; var field: String? }
        var error: Body
    }

    private static func error(from response: HTTPURLResponse, data: Data) -> SocialError {
        let body = try? JSONDecoder().decode(ErrorEnvelope.self, from: data).error
        let retryAfter = (response.value(forHTTPHeaderField: "Retry-After")).flatMap { Int($0) }
        return SocialError.from(status: response.statusCode, code: body?.code, message: body?.message,
                                field: body?.field, retryAfter: retryAfter)
    }

    // MARK: JSON

    static func path(_ id: UUID) -> String { id.uuidString.lowercased() }

    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            let withFraction = ISO8601DateFormatter()
            withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = withFraction.date(from: text) ?? ISO8601DateFormatter().date(from: text) { return date }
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
