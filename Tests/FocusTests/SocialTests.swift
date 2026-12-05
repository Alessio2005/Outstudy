import XCTest
@testable import Focus

// Tests voor de vriendenfunctie. Er wordt geen echte server gebruikt: MockSocialAPI voor de logica
// en een URLProtocol-stub voor de HTTP-laag. Alle e-mailadressen zijn @example.com.

final class SocialValidationTests: XCTestCase {
    func testUsernameRules() {
        XCTAssertNil(SocialValidation.usernameProblem("sam_studeert"))
        XCTAssertNil(SocialValidation.usernameProblem("  Sam.B  "), "hoofdletters en spaties worden genormaliseerd")
        XCTAssertNotNil(SocialValidation.usernameProblem("ab"))
        XCTAssertNotNil(SocialValidation.usernameProblem(String(repeating: "a", count: 21)))
        XCTAssertNotNil(SocialValidation.usernameProblem("sam bakker"))
        XCTAssertNotNil(SocialValidation.usernameProblem("sam!"))
        XCTAssertNotNil(SocialValidation.usernameProblem(".sam"))
        XCTAssertNotNil(SocialValidation.usernameProblem("sam."))
        XCTAssertNotNil(SocialValidation.usernameProblem("séb"))
        XCTAssertNotNil(SocialValidation.usernameProblem("sam..b"))
        XCTAssertNotNil(SocialValidation.usernameProblem("_sam"))
    }

    func testPasswordLength() {
        XCTAssertNotNil(SocialValidation.passwordProblem("kort"))
        XCTAssertNotNil(SocialValidation.passwordProblem("elf tekens!"))
        XCTAssertNil(SocialValidation.passwordProblem("twaalf tekens"))
        XCTAssertNotNil(SocialValidation.passwordProblem(String(repeating: "x", count: 129)))
    }

    func testEmail() {
        XCTAssertNil(SocialValidation.emailProblem("sam@example.com"))
        XCTAssertNotNil(SocialValidation.emailProblem("sam@"))
        XCTAssertNotNil(SocialValidation.emailProblem("sam.example.com"))
        XCTAssertNotNil(SocialValidation.emailProblem("sam @example.com"))
    }

    func testInviteCodeFromLinks() {
        XCTAssertEqual(SocialValidation.inviteCode(from: URL(string: "focusblok://invite/K7Q2M9XD")!), "K7Q2M9XD")
        XCTAssertEqual(SocialValidation.inviteCode(from: URL(string: "focusblok://invite/k7q2-m9xd")!), "K7Q2M9XD")
        XCTAssertEqual(SocialValidation.inviteCode(from: URL(string: "https://example.com/i/K7Q2M9XD")!), "K7Q2M9XD")
        XCTAssertNil(SocialValidation.inviteCode(from: URL(string: "focusblok://invite/KORT")!))
        XCTAssertNil(SocialValidation.inviteCode(from: URL(string: "focusblok://iets/K7Q2M9XD")!))
    }
}

final class SocialConfigTests: XCTestCase {
    func testOnlyHTTPSIsAccepted() {
        XCTAssertEqual(SocialConfig.mode(info: ["FocusBlokAPIBaseURL": "https://api.example.com/v1"]),
                       .live(URL(string: "https://api.example.com/v1")!))
        XCTAssertEqual(SocialConfig.mode(info: ["FocusBlokAPIBaseURL": "http://api.example.com/v1"]), .disabled)
        XCTAssertEqual(SocialConfig.mode(info: ["FocusBlokAPIBaseURL": "http://api.example.com/v1", "FocusBlokSocialDemo": "YES"]), .demo)
    }

    func testDisabledWithoutServerOrDemo() {
        XCTAssertEqual(SocialConfig.mode(info: [:]), .disabled)
        XCTAssertEqual(SocialConfig.mode(info: ["FocusBlokAPIBaseURL": "", "FocusBlokSocialDemo": "NO"]), .disabled)
    }
}

final class StatsUploadTests: XCTestCase {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        return cal
    }

    private func date(_ text: String) -> Date {
        let f = ISO8601DateFormatter()
        return f.date(from: text)!
    }

    func testNothingSharedSendsOnlyNulls() throws {
        let upload = StatsUpload.make(sessions: [(date("2026-12-05T10:00:00Z"), 50)], streak: 4,
                                      sharing: SharingSettings(), now: date("2026-12-05T12:00:00Z"), calendar: calendar)
        XCTAssertNil(upload.days)
        XCTAssertNil(upload.totalFocusMinutes)
        XCTAssertNil(upload.xp)
        XCTAssertNil(upload.streak)
        XCTAssertFalse(SharingSettings().sharesAnything)

        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(upload)) as! [String: Any]
        XCTAssertEqual(Set(json.keys), ["timeZone", "days", "totalFocusMinutes", "xp", "streak"])
        XCTAssertTrue(json["xp"] is NSNull, "niet gedeeld moet als null meegaan, zodat de server het wist")
        XCTAssertTrue(json["days"] is NSNull)
    }

    func testOnlyChosenFieldsAreSharedAndNeverXP() {
        let upload = StatsUpload.make(sessions: [(date("2026-12-05T10:00:00Z"), 50)], streak: 4,
                                      sharing: SharingSettings(focusMinutes: false, xp: true, streak: true),
                                      now: date("2026-12-05T12:00:00Z"), calendar: calendar)
        XCTAssertNil(upload.xp, "XP mag nooit mee (Family Controls, DPLA)")
        XCTAssertEqual(upload.streak, 4)
        XCTAssertNil(upload.days)
        XCTAssertFalse(SharingSettings(focusMinutes: false, xp: true, streak: false).sharesAnything)
    }

    func testMinutesAreSummedPerLocalDay() {
        let sessions: [(start: Date, minutes: Int)] = [
            (date("2026-12-05T08:00:00Z"), 25),
            (date("2026-12-05T13:00:00Z"), 50),
            (date("2026-12-04T23:30:00Z"), 40), // 00:30 op 5 december in Amsterdam
            (date("2026-12-03T10:00:00Z"), 0),
            (date("2026-09-01T10:00:00Z"), 60), // buiten het venster van 62 dagen, wel in het totaal
        ]
        let upload = StatsUpload.make(sessions: sessions, streak: 0,
                                      sharing: SharingSettings(focusMinutes: true),
                                      now: date("2026-12-05T20:00:00Z"), calendar: calendar)
        XCTAssertEqual(upload.timeZone, "Europe/Amsterdam")
        XCTAssertEqual(upload.days, [StatsUpload.Day(date: "2026-12-05", focusMinutes: 115)])
        XCTAssertEqual(upload.totalFocusMinutes, 175)
    }

    func testUploadContainsNoPrivateFields() throws {
        let upload = StatsUpload.make(sessions: [(Date(), 30)], streak: 1,
                                      sharing: SharingSettings(focusMinutes: true, xp: true, streak: true))
        let text = String(data: try JSONEncoder().encode(upload), encoding: .utf8)!
        for forbidden in ["task", "subject", "note", "list", "attempt", "app", "token"] {
            XCTAssertFalse(text.lowercased().contains("\"\(forbidden)"), "\(forbidden) hoort niet in de upload")
        }
    }
}

final class LeaderboardRankTests: XCTestCase {
    func testTiesShareRank() {
        let users = (0..<4).map { PublicUser(id: UUID(), username: "u\($0)") }
        let entries = MockSocialAPI.rank([(users[0], 50, false), (users[1], 80, true), (users[2], 50, false), (users[3], 10, false)])
        XCTAssertEqual(entries.map(\.rank), [1, 2, 2, 4])
        XCTAssertEqual(entries.map(\.value), [80, 50, 50, 10])
        XCTAssertTrue(entries[0].isMe)
    }

    func testMetricFormatting() {
        XCTAssertEqual(LeaderboardMetric.focusMinutes.format(45), "45 min")
        XCTAssertEqual(LeaderboardMetric.focusMinutes.format(120), "2 u")
        XCTAssertEqual(LeaderboardMetric.focusMinutes.format(135), "2 u 15 min")
        XCTAssertEqual(LeaderboardMetric.streak.format(1), "1 dag")
        XCTAssertFalse(LeaderboardMetric.shown.contains(.xp))
    }
}

@MainActor
final class SocialStoreTests: XCTestCase {
    // Elke test maakt een nieuwe XCTestCase-instantie, dus dit begint steeds leeg.
    private lazy var api = MockSocialAPI()
    private lazy var social = SocialStore(api: api, mode: .demo)

    private func registerSam() async throws {
        try await social.register(username: "Sam_Test", password: "lang-genoeg-wachtwoord", email: "sam@example.com", isAtLeast16: true)
    }

    func testRegisterSignsInAndSharesNothingByDefault() async throws {
        XCTAssertFalse(social.isSignedIn)
        try await registerSam()
        XCTAssertTrue(social.isSignedIn)
        XCTAssertEqual(social.me?.username, "sam_test")
        XCTAssertFalse(social.sharing.sharesAnything)
        XCTAssertNil(social.me?.email, "e-mail pas na verificatie")
        XCTAssertEqual(social.me?.pendingEmail, "sam@example.com")
    }

    func testRegisterRequiresSixteen() async throws {
        do {
            try await social.register(username: "jong", password: "lang-genoeg-wachtwoord", email: "", isAtLeast16: false)
            XCTFail("verwacht ageRequirement")
        } catch {
            XCTAssertEqual(error as? SocialError, .ageRequirement)
        }
        XCTAssertFalse(social.isSignedIn)
    }

    func testLoginWithUsername() async throws {
        api.addUser(username: "noor", password: "noor-wachtwoord-123")
        try await social.login(identifier: "Noor", password: "noor-wachtwoord-123")
        XCTAssertEqual(social.me?.username, "noor")
    }

    func testDuplicateUsernameIsRejected() async throws {
        api.addUser(username: "sam_test")
        do {
            try await registerSam()
            XCTFail("verwacht usernameTaken")
        } catch {
            XCTAssertEqual(error as? SocialError, .usernameTaken)
        }
        XCTAssertFalse(social.isSignedIn)
    }

    func testSyncDoesNothingWhenNothingShared() async throws {
        try await registerSam()
        await social.syncStats(sessions: [(Date(), 30)], streak: 2)
        XCTAssertNil(api.lastUpload)
    }

    func testSharingSendsOnlyChosenStatsAndAppearsOnLeaderboard() async throws {
        try await registerSam()
        try await social.updateSharing(SharingSettings(focusMinutes: true, xp: true, streak: false),
                                       sessions: [(Date(), 30)], streak: 2)
        XCTAssertEqual(api.lastUpload?.totalFocusMinutes, 30)
        XCTAssertNil(api.lastUpload?.xp)
        XCTAssertEqual(social.sharing.xp, false, "XP-delen wordt altijd uitgezet")

        social.metric = .focusMinutes
        social.period = .all
        await social.loadLeaderboard()
        XCTAssertEqual(social.leaderboard?.entries.first?.isMe, true)
        XCTAssertEqual(social.leaderboard?.entries.first?.value, 30)

        social.metric = .streak
        await social.loadLeaderboard()
        XCTAssertEqual(social.leaderboard?.entries.count, 0, "wie streak niet deelt, staat niet in die ranglijst")
    }

    func testSyncIsThrottledUnlessForced() async throws {
        try await registerSam()
        try await social.updateSharing(SharingSettings(focusMinutes: true), sessions: [(Date(), 30)], streak: 0)
        await social.syncStats(sessions: [(Date(), 60)], streak: 0)
        XCTAssertEqual(api.lastUpload?.totalFocusMinutes, 30, "binnen 5 minuten niet opnieuw")
        await social.syncStats(sessions: [(Date(), 60)], streak: 0, force: true)
        XCTAssertEqual(api.lastUpload?.totalFocusMinutes, 60)
    }

    func testFriendRequestFlow() async throws {
        let noor = api.addUser(username: "noor", sharing: SharingSettings(focusMinutes: true))
        try await registerSam()
        try await social.sendRequest(to: "Noor")
        XCTAssertEqual(social.requests.outgoing.map(\.to.username), ["noor"])

        do {
            try await social.sendRequest(to: "noor")
            XCTFail("verwacht requestExists")
        } catch {
            XCTAssertEqual(error as? SocialError, .requestExists)
        }

        do {
            try await social.sendRequest(to: "bestaat_niet")
            XCTFail("verwacht notFound")
        } catch {
            XCTAssertEqual(error as? SocialError, .notFound)
        }
        _ = noor
    }

    func testRequestToSomeoneWhoAlreadyAskedMakesFriends() async throws {
        let noor = api.addUser(username: "noor", password: "noor-wachtwoord-123")
        try await registerSam()
        await api.logout()
        _ = try await api.login(identifier: "noor", password: "noor-wachtwoord-123")
        _ = try await api.sendFriendRequest(username: "sam_test")
        await api.logout()
        _ = try await api.login(identifier: "sam_test", password: "lang-genoeg-wachtwoord")

        let friendsNow = try await social.sendRequest(to: "noor")
        XCTAssertTrue(friendsNow)
        XCTAssertEqual(social.friends.map(\.id), [noor])
    }

    func testAcceptIncomingRequestAddsFriend() async throws {
        try await registerSam()
        let samID = social.me!.id
        let lisa = api.addUser(username: "lisa", email: "lisa@example.com", password: "lisa-wachtwoord")
        // Lisa stuurt Sam een verzoek.
        await api.logout()
        _ = try await api.login(identifier: "lisa@example.com", password: "lisa-wachtwoord")
        _ = try await api.sendFriendRequest(username: "sam_test")
        await api.logout()
        _ = try await api.login(identifier: "sam_test", password: "lang-genoeg-wachtwoord")

        await social.reload()
        XCTAssertEqual(social.incomingCount, 1)
        try await social.accept(social.requests.incoming[0])
        XCTAssertEqual(social.friends.map(\.id), [lisa])
        XCTAssertEqual(social.incomingCount, 0)
        XCTAssertEqual(api.friendships[samID]?[lisa] != nil, true)
    }

    func testBlockRemovesFriendAndHidesUser() async throws {
        try await registerSam()
        let samID = social.me!.id
        let daan = api.addUser(username: "daan")
        let invite = try await social.createInvite()
        // Daan gebruikt Sams code.
        await api.logout()
        _ = try await api.login(identifier: "daan@example.com", password: "geheim-wachtwoord")
        _ = try await api.redeemInvite(code: invite.code)
        await api.logout()
        _ = try await api.login(identifier: "sam_test", password: "lang-genoeg-wachtwoord")
        await social.reload()
        XCTAssertEqual(social.friends.map(\.id), [daan])

        let user = social.friends[0].user
        try await social.block(user)
        XCTAssertTrue(social.friends.isEmpty)
        XCTAssertEqual(social.blocked, [user])
        XCTAssertNil(api.friendships[samID]?[daan])

        do {
            _ = try await api.lookup(username: "daan")
            XCTFail("geblokkeerde gebruiker hoort niet vindbaar te zijn")
        } catch {
            XCTAssertEqual(error as? SocialError, .notFound)
        }

        try await social.report(user, reason: .cheating, details: "  ")
        XCTAssertEqual(api.reports.count, 1)
        XCTAssertEqual(api.reports.first?.reason, .cheating)
    }

    func testOwnInviteCodeCannotBeRedeemed() async throws {
        try await registerSam()
        let invite = try await social.createInvite()
        do {
            try await social.redeemInvite(invite.code)
            XCTFail("eigen code mag niet")
        } catch {
            XCTAssertEqual(error as? SocialError, .notFound)
        }
    }

    func testDeleteAccountNeedsPasswordAndRemovesEverything() async throws {
        let noor = api.addUser(username: "noor")
        try await registerSam()
        let samID = social.me!.id
        try await social.sendRequest(to: "noor")

        do {
            try await social.deleteAccount(password: "verkeerd-wachtwoord")
            XCTFail("verkeerd wachtwoord hoort te falen")
        } catch {
            XCTAssertEqual(error as? SocialError, .invalidCredentials)
        }
        XCTAssertTrue(social.isSignedIn)

        try await social.deleteAccount(password: "lang-genoeg-wachtwoord")
        XCTAssertFalse(social.isSignedIn)
        XCTAssertNil(api.accounts[samID])
        XCTAssertTrue(api.requests.isEmpty)
        XCTAssertNil(api.friendships[noor]?[samID])
        XCTAssertTrue(social.friends.isEmpty)
    }

    func testUnauthorizedSignsOutLocally() async throws {
        try await registerSam()
        api.failNextCall = .unauthorized
        await social.loadLeaderboard()
        XCTAssertFalse(social.isSignedIn)
    }

    func testOfflineKeepsSession() async throws {
        try await registerSam()
        api.failNextCall = .offline
        await social.loadLeaderboard()
        XCTAssertTrue(social.isSignedIn)
        XCTAssertEqual(social.message, SocialError.offline.errorDescription)
    }

    func testInviteLinkBeforeLoginIsRemembered() {
        XCTAssertTrue(social.handle(url: URL(string: "focusblok://invite/K7Q2M9XD")!))
        XCTAssertEqual(social.pendingInviteCode, "K7Q2M9XD")
        XCTAssertNotNil(social.notice)
        XCTAssertFalse(social.handle(url: URL(string: "https://example.com/iets")!))
    }
}

// MARK: - HTTP-laag

final class StubURLProtocol: URLProtocol {
    static var handler: ((URLRequest) throws -> (Int, [String: String], Data))?
    static var requests: [URLRequest] = []

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var request = request
        // URLSession zet de body om in een stream; lees hem terug voor de tests.
        if request.httpBody == nil, let stream = request.httpBodyStream {
            stream.open()
            var data = Data()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let read = stream.read(&buffer, maxLength: buffer.count)
                if read <= 0 { break }
                data.append(buffer, count: read)
            }
            stream.close()
            request.httpBody = data
        }
        Self.requests.append(request)
        do {
            guard let handler = Self.handler else { throw URLError(.badServerResponse) }
            let (status, headers, data) = try handler(request)
            let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

final class HTTPSocialAPITests: XCTestCase {
    private let base = URL(string: "https://api.example.com/v1")!
    private var tokens: InMemoryTokenStore!
    private var api: HTTPSocialAPI!

    private let meJSON = """
    {"id":"6f1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a11","username":"sam_test","email":null,"pendingEmail":"sam@example.com",
     "emailVerified":false,"hasPassword":true,"appleLinked":false,"createdAt":"2026-12-05T14:00:00.123Z",
     "timeZone":"Europe/Amsterdam","sharing":{"focusMinutes":true,"xp":false,"streak":false}}
    """

    private var me: Me {
        try! HTTPSocialAPI.decoder.decode(Me.self, from: Data(meJSON.utf8))
    }

    override func setUp() {
        StubURLProtocol.requests = []
        StubURLProtocol.handler = nil
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        tokens = InMemoryTokenStore()
        api = HTTPSocialAPI(baseURL: base, tokens: tokens, session: URLSession(configuration: config))
    }

    private func json(_ text: String) -> Data { Data(text.utf8) }

    func testLoginStoresTokensAndNotPassword() async throws {
        StubURLProtocol.handler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://api.example.com/v1/auth/login")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
            return (200, [:], self.json(#"{"accessToken":"A1","refreshToken":"R1","expiresIn":900,"user":\#(self.meJSON)}"#))
        }
        let result = try await api.login(identifier: "sam@example.com", password: "lang-genoeg-wachtwoord")
        XCTAssertEqual(result.username, "sam_test")
        let stored = try XCTUnwrap(tokens.load())
        XCTAssertEqual(stored.accessToken, "A1")
        XCTAssertEqual(stored.refreshToken, "R1")
        let storedJSON = String(data: try JSONEncoder().encode(stored), encoding: .utf8)!
        XCTAssertFalse(storedJSON.contains("lang-genoeg-wachtwoord"))
    }

    func testExpiredTokenIsRefreshedOnceAndRetried() async throws {
        try tokens.save(StoredSession(accessToken: "OUD", refreshToken: "R1", me: me))
        StubURLProtocol.handler = { request in
            switch (request.url!.path, request.value(forHTTPHeaderField: "Authorization")) {
            case ("/v1/friends", "Bearer OUD"):
                return (401, [:], self.json(#"{"error":{"code":"token_expired","message":"verlopen"}}"#))
            case ("/v1/auth/refresh", nil):
                let body = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: String]
                XCTAssertEqual(body?["refreshToken"], "R1")
                return (200, [:], self.json(#"{"accessToken":"NIEUW","refreshToken":"R2","expiresIn":900,"user":\#(self.meJSON)}"#))
            case ("/v1/friends", "Bearer NIEUW"):
                return (200, [:], self.json(#"{"friends":[]}"#))
            default:
                XCTFail("onverwacht verzoek \(request)")
                return (500, [:], Data())
            }
        }
        let friends = try await api.friends()
        XCTAssertTrue(friends.isEmpty)
        XCTAssertEqual(tokens.load()?.accessToken, "NIEUW")
        XCTAssertEqual(tokens.load()?.refreshToken, "R2")
        XCTAssertEqual(StubURLProtocol.requests.count, 3)
    }

    func testRevokedRefreshTokenSignsOut() async throws {
        try tokens.save(StoredSession(accessToken: "OUD", refreshToken: "INGETROKKEN", me: me))
        StubURLProtocol.handler = { _ in
            (401, [:], self.json(#"{"error":{"code":"unauthorized","message":"nee"}}"#))
        }
        do {
            _ = try await api.friends()
            XCTFail("verwacht unauthorized")
        } catch {
            XCTAssertEqual(error as? SocialError, .unauthorized)
        }
        XCTAssertNil(tokens.load(), "tokens moeten weg na een ingetrokken sessie")
    }

    func testErrorCodesAreMapped() async throws {
        StubURLProtocol.handler = { _ in
            (409, [:], self.json(#"{"error":{"code":"username_taken","message":"bezet"}}"#))
        }
        do {
            _ = try await api.register(username: "sam_test", password: "lang-genoeg-wachtwoord", email: nil, isAtLeast16: true)
            XCTFail("verwacht fout")
        } catch {
            XCTAssertEqual(error as? SocialError, .usernameTaken)
        }

        StubURLProtocol.handler = { _ in (429, ["Retry-After": "120"], Data()) }
        do {
            _ = try await api.login(identifier: "sam@example.com", password: "x")
            XCTFail("verwacht fout")
        } catch {
            XCTAssertEqual(error as? SocialError, .rateLimited(retryAfter: 120))
        }

        StubURLProtocol.handler = { _ in (401, [:], self.json(#"{"error":{"code":"invalid_credentials"}}"#)) }
        do {
            _ = try await api.login(identifier: "sam@example.com", password: "x")
            XCTFail("verwacht fout")
        } catch {
            XCTAssertEqual(error as? SocialError, .invalidCredentials)
        }
    }

    func testOfflineIsReported() async throws {
        try tokens.save(StoredSession(accessToken: "A", refreshToken: "R", me: me))
        StubURLProtocol.handler = { _ in throw URLError(.notConnectedToInternet) }
        do {
            _ = try await api.friends()
            XCTFail("verwacht offline")
        } catch {
            XCTAssertEqual(error as? SocialError, .offline)
        }
        XCTAssertNotNil(tokens.load(), "zonder netwerk blijf je ingelogd")
    }

    func testLeaderboardRequestAndDecoding() async throws {
        try tokens.save(StoredSession(accessToken: "A", refreshToken: "R", me: me))
        StubURLProtocol.handler = { request in
            let items = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
            XCTAssertEqual(Set(items.map { "\($0.name)=\($0.value ?? "")" }), ["period=week", "metric=focusMinutes"])
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer A")
            return (200, [:], self.json("""
            {"period":"week","metric":"focusMinutes","startsOn":"2026-11-30","updatedAt":"2026-12-05T14:00:00Z",
             "entries":[{"rank":1,"user":{"id":"6f1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a11","username":"sam_test"},"value":340,"isMe":true}]}
            """))
        }
        let board = try await api.leaderboard(period: .week, metric: .focusMinutes)
        XCTAssertEqual(board.entries.first?.value, 340)
        XCTAssertEqual(board.startsOn, "2026-11-30")
    }

    func testDeleteAccountClearsTokens() async throws {
        try tokens.save(StoredSession(accessToken: "A", refreshToken: "R", me: me))
        StubURLProtocol.handler = { request in
            XCTAssertEqual(request.httpMethod, "DELETE")
            XCTAssertEqual(request.url?.path, "/v1/me")
            let body = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: String]
            XCTAssertEqual(body?["password"], "lang-genoeg-wachtwoord")
            return (204, [:], Data())
        }
        try await api.deleteAccount(password: "lang-genoeg-wachtwoord")
        XCTAssertNil(tokens.load())
    }

    func testStatsUploadSendsNullForUnshared() async throws {
        try tokens.save(StoredSession(accessToken: "A", refreshToken: "R", me: me))
        StubURLProtocol.handler = { request in
            XCTAssertEqual(request.httpMethod, "PUT")
            let body = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any]
            XCTAssertTrue(body?["xp"] is NSNull)
            XCTAssertEqual(body?["totalFocusMinutes"] as? Int, 30)
            return (204, [:], Data())
        }
        let upload = StatsUpload.make(sessions: [(Date(), 30)], streak: 3, sharing: SharingSettings(focusMinutes: true))
        try await api.uploadStats(upload)
    }

    func testRegisterSendsAgeConfirmationAndOmitsEmptyEmail() async throws {
        StubURLProtocol.handler = { request in
            let body = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any] ?? [:]
            XCTAssertEqual(body["isAtLeast16"] as? Bool, true)
            XCTAssertEqual(body["username"] as? String, "sam_test")
            XCTAssertEqual(body["acceptedPrivacyVersion"] as? String, SocialConfig.privacyVersion)
            XCTAssertNil(body["email"], "geen e-mail = veld weglaten (server weigert onbekende/lege velden)")
            return (201, [:], self.json(#"{"accessToken":"A1","refreshToken":"R1","tokenType":"Bearer","expiresIn":900,"user":\#(self.meJSON)}"#))
        }
        let me = try await api.register(username: "sam_test", password: "lang-genoeg-wachtwoord", email: nil, isAtLeast16: true)
        XCTAssertNil(me.email)
        XCTAssertEqual(me.pendingEmail, "sam@example.com")
    }

    func testAgeRequirementIsMapped() async throws {
        StubURLProtocol.handler = { _ in (400, [:], self.json(#"{"error":{"code":"age_requirement","message":"16+"}}"#)) }
        do {
            _ = try await api.register(username: "sam_test", password: "lang-genoeg-wachtwoord", email: nil, isAtLeast16: false)
            XCTFail("verwacht fout")
        } catch {
            XCTAssertEqual(error as? SocialError, .ageRequirement)
        }
    }

    func testChangePasswordStoresNewTokens() async throws {
        try tokens.save(StoredSession(accessToken: "A", refreshToken: "R", me: me))
        StubURLProtocol.handler = { request in
            XCTAssertEqual(request.url?.path, "/v1/me/password")
            return (200, [:], self.json(#"{"accessToken":"A2","refreshToken":"R2","tokenType":"Bearer","expiresIn":900,"user":\#(self.meJSON)}"#))
        }
        try await api.changePassword(current: "oud-wachtwoord-123", new: "nieuw-wachtwoord-123")
        XCTAssertEqual(tokens.load()?.accessToken, "A2")
        XCTAssertEqual(tokens.load()?.refreshToken, "R2")
    }

    func testFriendRequestCanBecomeFriendshipImmediately() async throws {
        try tokens.save(StoredSession(accessToken: "A", refreshToken: "R", me: me))
        StubURLProtocol.handler = { _ in
            (200, [:], self.json(#"{"user":{"id":"7a1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a22","username":"noor"},"since":"2026-12-05T14:00:00Z"}"#))
        }
        let result = try await api.sendFriendRequest(username: "noor")
        guard case let .friends(friend) = result else { return XCTFail("verwacht directe vriendschap") }
        XCTAssertEqual(friend.user.username, "noor")

        StubURLProtocol.handler = { _ in
            (201, [:], self.json(#"{"id":"8a1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a33","from":{"id":"6f1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a11","username":"sam_test"},"to":{"id":"7a1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a22","username":"noor"},"createdAt":"2026-12-05T14:00:00Z"}"#))
        }
        guard case .requested = try await api.sendFriendRequest(username: "noor") else { return XCTFail("verwacht open verzoek") }
    }

    func testLogoutEverywhereClearsTokens() async throws {
        try tokens.save(StoredSession(accessToken: "A", refreshToken: "R", me: me))
        StubURLProtocol.handler = { request in
            XCTAssertEqual(request.url?.path, "/v1/auth/logout-all")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer A")
            return (204, [:], Data())
        }
        try await api.logoutEverywhere()
        XCTAssertNil(tokens.load())
    }
}
