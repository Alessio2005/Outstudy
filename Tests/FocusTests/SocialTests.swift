import XCTest
@testable import Focus

// Tests voor de vriendenfunctie. Er wordt geen echte server gebruikt: MockSocialAPI voor de logica
// en een URLProtocol-stub voor de Supabase-HTTP-laag. Geen echte accounts of e-mailadressen.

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

    func testPasswordPatterns() {
        XCTAssertNotNil(SocialValidation.passwordProblem("aaaaaaaaaaaa"), "te weinig verschillende tekens")
        XCTAssertNotNil(SocialValidation.passwordProblem("123456789012"), "reeks")
        XCTAssertNotNil(SocialValidation.passwordProblem("qwertyuiopas"), "toetsenbordreeks")
        XCTAssertNotNil(SocialValidation.passwordProblem("ikbensam_test!", username: "sam_test"), "bevat gebruikersnaam")
        XCTAssertNil(SocialValidation.passwordProblem("lange zin met paard 42", username: "sam_test"))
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
    private let url = "https://efrcliycffavngstleqh.supabase.co"

    func testLiveNeedsHTTPSAndPublishableKey() {
        XCTAssertEqual(SocialConfig.mode(info: ["FocusBlokSupabaseURL": url, "FocusBlokSupabaseKey": "sb_publishable_abc123"]),
                       .live(url: URL(string: url)!, key: "sb_publishable_abc123"))
        XCTAssertEqual(SocialConfig.mode(info: ["FocusBlokSupabaseURL": "http://efrcliycffavngstleqh.supabase.co",
                                                "FocusBlokSupabaseKey": "sb_publishable_abc123"]), .disabled)
        XCTAssertEqual(SocialConfig.mode(info: ["FocusBlokSupabaseURL": url, "FocusBlokSupabaseKey": ""]), .disabled)
        XCTAssertEqual(SocialConfig.mode(info: ["FocusBlokSupabaseURL": url, "FocusBlokSupabaseKey": "", "FocusBlokSocialDemo": "YES"]), .demo)
    }

    func testSecretKeysAreRefused() {
        XCTAssertFalse(SocialConfig.isPublishableKey("sb_secret_abc123"))
        // JWT met role=service_role (header.payload.handtekening, payload {"role":"service_role"}).
        XCTAssertFalse(SocialConfig.isPublishableKey("eyJhbGciOiJIUzI1NiJ9.eyJyb2xlIjoic2VydmljZV9yb2xlIn0.x"))
        // JWT met role=anon mag wel (oude publieke sleutel).
        XCTAssertTrue(SocialConfig.isPublishableKey("eyJhbGciOiJIUzI1NiJ9.eyJyb2xlIjoiYW5vbiJ9.x"))
        XCTAssertEqual(SocialConfig.mode(info: ["FocusBlokSupabaseURL": url, "FocusBlokSupabaseKey": "sb_secret_abc123"]), .disabled)
    }

    func testSessionIsClearedOnlyOnFirstLaunchAfterInstall() {
        let suite = "focusblok.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = KeychainTokenStore(service: "nl.focusapp.focus.tests.\(UUID().uuidString)")
        XCTAssertTrue(store.clearIfFreshInstall(defaults: defaults), "eerste start: oude sessie weg")
        XCTAssertFalse(store.clearIfFreshInstall(defaults: defaults), "daarna blijft de sessie staan")
    }

    func testDisabledWithoutServerOrDemo() {
        XCTAssertEqual(SocialConfig.mode(info: [:]), .disabled)
        XCTAssertEqual(SocialConfig.mode(info: ["FocusBlokSocialDemo": "NO"]), .disabled)
    }
}

/// Wat er naar de server gaat. De cijfers zelf komen uit `LeaderboardStats` (getest in de compliance-tests);
/// hier wordt getest dat alleen het gedeelde meegaat.
final class StatsUploadTests: XCTestCase {
    private let stats = LeaderboardStats(
        timeZone: "Europe/Amsterdam",
        days: [.init(date: "2026-12-05", focusMinutes: 115)],
        totalFocusMinutes: 175,
        xp: 175,
        streak: 4
    )

    func testNothingSharedSendsOnlyNulls() throws {
        let upload = StatsUpload.make(from: stats, sharing: SharingSettings())
        XCTAssertNil(upload.days)
        XCTAssertNil(upload.totalFocusMinutes)
        XCTAssertNil(upload.xp)
        XCTAssertNil(upload.streak)
        XCTAssertFalse(SharingSettings().sharesAnything)

        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(upload)) as! [String: Any]
        XCTAssertTrue(upload.isEmpty)
        XCTAssertNil(upload.timeZone, "geen tijdzone als er niets gedeeld wordt")
        XCTAssertTrue(json.isEmpty, "niets gedeeld = lege body")
    }

    func testOnlyChosenFieldsAreShared() {
        let upload = StatsUpload.make(from: stats, sharing: SharingSettings(focusMinutes: false, xp: true, streak: true))
        XCTAssertEqual(upload.xp, 175)
        XCTAssertEqual(upload.streak, 4)
        XCTAssertNil(upload.days)
        XCTAssertNil(upload.totalFocusMinutes)

        let minutesOnly = StatsUpload.make(from: stats, sharing: SharingSettings(focusMinutes: true))
        XCTAssertEqual(minutesOnly.days, [StatsUpload.Day(date: "2026-12-05", focusMinutes: 115)])
        XCTAssertEqual(minutesOnly.totalFocusMinutes, 175)
        XCTAssertEqual(minutesOnly.timeZone, "Europe/Amsterdam")
        XCTAssertNil(minutesOnly.xp)

        let json = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(minutesOnly)) as! [String: Any]
        XCTAssertEqual(Set(json.keys), ["p_time_zone", "p_days", "p_total_focus_minutes"], "RPC-parameters, niet-gedeeld weggelaten")
    }

    func testFocusXPIgnoresProfileBonus() {
        // Profiel-XP bevat een bonus uit Schermtijd-pogingen; focus-XP is alleen gefocuste minuten.
        let session = StudySession(startedAt: Date(), endedAt: Date(), plannedFocusMinutes: 50, focusedMinutes: 50,
                                   task: "Geheime taak", subject: "Vak", listName: "Lijst", strict: false, attempts: 0,
                                   completed: true, reward: SessionReward(xp: 60, coins: 5, freeMinutes: 10))
        let upload = StatsUpload.make(from: LeaderboardStats.make(from: [session], streak: 1),
                                      sharing: SharingSettings(focusMinutes: true, xp: true, streak: true))
        XCTAssertEqual(upload.xp, 50)
        let text = String(data: try! JSONEncoder().encode(upload), encoding: .utf8)!
        XCTAssertFalse(text.contains("Geheime taak"))
        XCTAssertFalse(text.contains("Lijst"))
        XCTAssertFalse(text.contains("attempt"))
    }
}

final class LeaderboardRankTests: XCTestCase {
    override func setUp() { AppLanguage.set("nl") }
    override func tearDown() { AppLanguage.set(nil) }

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
        XCTAssertEqual(LeaderboardMetric.xp.format(300), "300 focus-XP")
    }
}

@MainActor
final class SocialStoreTests: XCTestCase {
    // Elke test maakt een nieuwe XCTestCase-instantie, dus dit begint steeds leeg.
    private lazy var api = MockSocialAPI()
    private lazy var social = SocialStore(api: api, mode: .demo)

    private func stats(_ minutes: Int, streak: Int = 0) -> LeaderboardStats {
        LeaderboardStats(timeZone: "Europe/Amsterdam", days: [], totalFocusMinutes: minutes, xp: minutes, streak: streak)
    }

    private func registerSam() async throws {
        try await social.register(username: "Sam_Test", password: "lang-genoeg-wachtwoord", isAtLeast16: true)
    }

    func testRegisterSignsInAndSharesNothingByDefault() async throws {
        XCTAssertFalse(social.isSignedIn)
        try await registerSam()
        XCTAssertTrue(social.isSignedIn)
        XCTAssertEqual(social.me?.username, "sam_test")
        XCTAssertFalse(social.sharing.sharesAnything)
    }

    func testRegisterRequiresSixteen() async throws {
        do {
            try await social.register(username: "jong", password: "lang-genoeg-wachtwoord", isAtLeast16: false)
            XCTFail("verwacht ageRequirement")
        } catch {
            XCTAssertEqual(error as? SocialError, .ageRequirement)
        }
        XCTAssertFalse(social.isSignedIn)
    }

    func testLoginWithUsername() async throws {
        api.addUser(username: "noor", password: "noor-wachtwoord-123")
        try await social.login(username: "Noor", password: "noor-wachtwoord-123")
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
        await social.syncStats(stats(30, streak: 2))
        await social.syncStats(stats(30, streak: 2), force: true)
        try await social.updateSharing(SharingSettings(), stats: stats(30, streak: 2))
        XCTAssertNil(api.lastUpload, "niets gedeeld: ook bij force geen upload en geen tijdzone")
    }

    func testImplausibleStatsAreIgnoredQuietly() async throws {
        try await registerSam()
        try await social.updateSharing(SharingSettings(focusMinutes: true), stats: stats(30))
        api.nextUploadError = SocialError.implausibleStats
        await social.syncStats(stats(9000), force: true)
        XCTAssertNil(social.message)
        XCTAssertTrue(social.isSignedIn)
        XCTAssertEqual(SocialError.from(status: 422, code: "implausible_stats", message: nil, field: nil, retryAfter: nil), .implausibleStats)
    }

    func testSharingSendsOnlyChosenStatsAndAppearsOnLeaderboard() async throws {
        try await registerSam()
        try await social.updateSharing(SharingSettings(focusMinutes: true, xp: false, streak: false), stats: stats(30, streak: 2))
        XCTAssertEqual(api.lastUpload?.totalFocusMinutes, 30)
        XCTAssertNil(api.lastUpload?.xp)
        XCTAssertNil(api.lastUpload?.streak)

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
        try await social.updateSharing(SharingSettings(focusMinutes: true), stats: stats(30))
        await social.syncStats(stats(60))
        XCTAssertEqual(api.lastUpload?.totalFocusMinutes, 30, "binnen 5 minuten niet opnieuw")
        await social.syncStats(stats(60), force: true)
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
        _ = try await api.login(username: "noor", password: "noor-wachtwoord-123")
        _ = try await api.sendFriendRequest(username: "sam_test")
        await api.logout()
        _ = try await api.login(username: "sam_test", password: "lang-genoeg-wachtwoord")

        let friendsNow = try await social.sendRequest(to: "noor")
        XCTAssertTrue(friendsNow)
        XCTAssertEqual(social.friends.map(\.id), [noor])
    }

    func testAcceptIncomingRequestAddsFriend() async throws {
        try await registerSam()
        let samID = social.me!.id
        let lisa = api.addUser(username: "lisa", password: "lisa-wachtwoord")
        // Lisa stuurt Sam een verzoek.
        await api.logout()
        _ = try await api.login(username: "lisa", password: "lisa-wachtwoord")
        _ = try await api.sendFriendRequest(username: "sam_test")
        await api.logout()
        _ = try await api.login(username: "sam_test", password: "lang-genoeg-wachtwoord")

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
        _ = try await api.login(username: "daan", password: "geheim-wachtwoord")
        _ = try await api.redeemInvite(code: invite.code)
        await api.logout()
        _ = try await api.login(username: "sam_test", password: "lang-genoeg-wachtwoord")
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
        await social.loadLeaderboard(force: true)
        XCTAssertFalse(social.isSignedIn)
    }

    func testOfflineKeepsSession() async throws {
        try await registerSam()
        api.failNextCall = .offline
        await social.loadLeaderboard(force: true)
        XCTAssertTrue(social.isSignedIn)
        XCTAssertEqual(social.message, SocialError.offline.errorDescription)
    }

    // MARK: Cache, optimistische UI

    func testLeaderboardIsCachedWithinTTL() async throws {
        try await registerSam()
        XCTAssertTrue(social.hasLoaded)
        api.failNextCall = .offline
        await social.loadLeaderboard()
        XCTAssertNil(social.message, "binnen de TTL geen nieuw verzoek naar de server")
        await social.loadLeaderboard(now: Date().addingTimeInterval(SocialStore.leaderboardTTL + 1))
        XCTAssertEqual(social.message, SocialError.offline.errorDescription, "na de TTL wel")
    }

    func testStatsUploadInvalidatesLeaderboardCache() async throws {
        try await registerSam()
        try await social.updateSharing(SharingSettings(focusMinutes: true), stats: stats(30))
        social.period = .all
        await social.loadLeaderboard()
        XCTAssertEqual(social.leaderboard?.entries.first?.value, 30)
        await social.syncStats(stats(45), force: true)
        await social.loadLeaderboard()
        XCTAssertEqual(social.leaderboard?.entries.first?.value, 45, "eigen nieuwe cijfers meteen zichtbaar")
    }

    func testSnapshotIsShownAtStartEvenWhenOffline() async throws {
        let cache = MemorySocialCache()
        let first = SocialStore(api: api, mode: .demo, cache: cache)
        try await first.register(username: "sam_test", password: "lang-genoeg-wachtwoord", isAtLeast16: true)
        let daan = api.addUser(username: "daan")
        let invite = try await first.createInvite()
        await api.logout()
        _ = try await api.login(username: "daan", password: "geheim-wachtwoord")
        _ = try await api.redeemInvite(code: invite.code)
        await api.logout()
        _ = try await api.login(username: "sam_test", password: "lang-genoeg-wachtwoord")
        await first.reload()
        XCTAssertEqual(cache.snapshot?.friends.map(\.id), [daan])

        // App opnieuw geopend zonder internet: de vriendenlijst staat er meteen.
        let second = SocialStore(api: api, mode: .demo, cache: cache)
        api.failNextCall = .offline
        await second.start()
        XCTAssertTrue(second.hasLoaded)
        XCTAssertEqual(second.friends.map(\.id), [daan])
    }

    func testCacheOfOtherUserIsIgnoredAndLogoutClearsIt() async throws {
        let cache = MemorySocialCache(SocialSnapshot(userID: UUID(), me: Me(id: UUID(), username: "iemand", createdAt: Date(),
            sharing: SharingSettings()), friends: [Friend(user: PublicUser(id: UUID(), username: "vreemd"), since: Date())]))
        try await registerSam()
        let store = SocialStore(api: api, mode: .demo, cache: cache)
        await store.start()
        XCTAssertFalse(store.friends.contains { $0.user.username == "vreemd" })
        XCTAssertEqual(cache.snapshot?.userID, store.me?.id)
        await store.logout()
        XCTAssertNil(cache.snapshot)
    }

    func testDeclineIsOptimisticAndRollsBackOnFailure() async throws {
        try await registerSam()
        _ = api.addUser(username: "lisa", password: "lisa-wachtwoord")
        await api.logout()
        _ = try await api.login(username: "lisa", password: "lisa-wachtwoord")
        _ = try await api.sendFriendRequest(username: "sam_test")
        await api.logout()
        _ = try await api.login(username: "sam_test", password: "lang-genoeg-wachtwoord")
        await social.reload()
        let request = try XCTUnwrap(social.requests.incoming.first)

        api.failNextCall = .offline
        do {
            try await social.decline(request)
            XCTFail("verwacht offline")
        } catch {
            XCTAssertEqual(error as? SocialError, .offline)
        }
        XCTAssertEqual(social.requests.incoming.map(\.id), [request.id], "verzoek staat er weer")

        try await social.decline(request)
        XCTAssertTrue(social.requests.incoming.isEmpty)
    }

    func testSendRequestNeedsNoExtraRoundTrip() async throws {
        _ = api.addUser(username: "noor")
        try await registerSam()
        try await social.sendRequest(to: "noor")
        XCTAssertEqual(social.requests.outgoing.map(\.to.username), ["noor"])
        await social.reload()
        XCTAssertEqual(social.requests.outgoing.map(\.to.username), ["noor"], "zelfde als wat de server zegt")
    }

    func testInviteLinkBeforeLoginIsRemembered() {
        XCTAssertTrue(social.handle(url: URL(string: "focusblok://invite/K7Q2M9XD")!))
        XCTAssertEqual(social.pendingInviteCode, "K7Q2M9XD")
        XCTAssertNotNil(social.notice)
        XCTAssertFalse(social.handle(url: URL(string: "https://example.com/iets")!))
    }

    func testInviteLinkWhenSignedInAsksForConfirmation() async throws {
        try await registerSam()
        XCTAssertTrue(social.handle(url: URL(string: "focusblok://invite/K7Q2M9XD")!))
        XCTAssertEqual(social.inviteToConfirm, "K7Q2M9XD")
        XCTAssertTrue(social.friends.isEmpty, "een link mag niet zonder bevestiging vrienden maken")
    }
}

// MARK: - Supabase-HTTP-laag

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

final class SupabaseSocialAPITests: XCTestCase {
    private let project = URL(string: "https://efrcliycffavngstleqh.supabase.co")!
    private let key = "sb_publishable_test"
    private var tokens: InMemoryTokenStore!
    private var api: SupabaseSocialAPI!

    private let samID = UUID(uuidString: "6f1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a11")!
    private let meJSON = """
    {"id":"6f1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a11","username":"sam_test","createdAt":"2026-12-05T18:41:03.285302+00:00",
     "timeZone":"Europe/Amsterdam","sharing":{"focusMinutes":true,"xp":false,"streak":false},
     "usernameChangedAt":null,"acceptedPrivacyVersion":"2026-12"}
    """

    private var me: Me {
        try! SupabaseSocialAPI.decoder.decode(Me.self, from: Data(meJSON.utf8))
    }

    override func setUp() {
        StubURLProtocol.requests = []
        StubURLProtocol.handler = nil
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        tokens = InMemoryTokenStore()
        api = SupabaseSocialAPI(projectURL: project, publishableKey: key, tokens: tokens, session: URLSession(configuration: config))
    }

    private func json(_ text: String) -> Data { Data(text.utf8) }
    private func body(_ request: URLRequest) -> [String: Any] {
        (try? JSONSerialization.jsonObject(with: request.httpBody ?? Data())) as? [String: Any] ?? [:]
    }
    private func tokenJSON(_ access: String, _ refresh: String) -> Data {
        json(#"{"access_token":"\#(access)","token_type":"bearer","expires_in":900,"refresh_token":"\#(refresh)","user":{"id":"6f1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a11"}}"#)
    }

    func testMicrosecondDatesAreParsed() {
        XCTAssertNotNil(SupabaseSocialAPI.parseDate("2026-12-05T18:41:03.285302+00:00"))
        XCTAssertNotNil(SupabaseSocialAPI.parseDate("2026-12-05T18:41:03Z"))
        XCTAssertNotNil(SupabaseSocialAPI.parseDate("2026-12-05T18:41:03.5Z"))
    }

    func testLoginResolvesUsernameThenSignsIn() async throws {
        StubURLProtocol.handler = { request in
            XCTAssertEqual(request.value(forHTTPHeaderField: "apikey"), "sb_publishable_test")
            switch request.url!.path {
            case "/rest/v1/rpc/resolve_login":
                XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
                XCTAssertEqual(self.body(request)["p_username"] as? String, "sam_test")
                return (200, [:], self.json(#""6f1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a11@users.focusblok.invalid""#))
            case "/auth/v1/token":
                XCTAssertEqual(request.url!.query, "grant_type=password")
                XCTAssertEqual(self.body(request)["email"] as? String, "6f1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a11@users.focusblok.invalid")
                return (200, [:], self.tokenJSON("A1", "R1"))
            case "/rest/v1/rpc/get_me":
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer A1")
                return (200, [:], self.json(self.meJSON))
            default:
                XCTFail("onverwacht \(request.url!)")
                return (500, [:], Data())
            }
        }
        let result = try await api.login(username: "sam_test", password: "lange zin met paard 42")
        XCTAssertEqual(result.username, "sam_test")
        let stored = try XCTUnwrap(tokens.load())
        XCTAssertEqual(stored.accessToken, "A1")
        XCTAssertEqual(stored.refreshToken, "R1")
        XCTAssertEqual(stored.me.id, samID)
        let storedJSON = String(data: try JSONEncoder().encode(stored), encoding: .utf8)!
        XCTAssertFalse(storedJSON.contains("lange zin met paard"), "wachtwoord wordt nooit bewaard")
    }

    func testWrongPasswordIsInvalidCredentials() async throws {
        StubURLProtocol.handler = { request in
            if request.url!.path == "/rest/v1/rpc/resolve_login" {
                return (200, [:], self.json(#""nep@users.focusblok.invalid""#))
            }
            return (400, [:], self.json(#"{"code":400,"error_code":"invalid_credentials","msg":"Invalid login credentials"}"#))
        }
        do {
            _ = try await api.login(username: "sam_test", password: "fout fout fout")
            XCTFail("verwacht fout")
        } catch {
            XCTAssertEqual(error as? SocialError, .invalidCredentials)
        }
        XCTAssertNil(tokens.load())
    }

    func testRegisterCallsEdgeFunctionThenSignsIn() async throws {
        StubURLProtocol.handler = { request in
            switch request.url!.path {
            case "/functions/v1/register":
                let body = self.body(request)
                XCTAssertEqual(Set(body.keys), ["username", "password", "isAtLeast16", "acceptedPrivacyVersion"])
                XCTAssertEqual(body["isAtLeast16"] as? Bool, true)
                XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
                return (201, [:], self.json(#"{"userId":"6f1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a11","username":"sam_test","loginEmail":"6f1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a11@users.focusblok.invalid"}"#))
            case "/auth/v1/token": return (200, [:], self.tokenJSON("A1", "R1"))
            case "/rest/v1/rpc/get_me": return (200, [:], self.json(self.meJSON))
            default: return (500, [:], Data())
            }
        }
        let result = try await api.register(username: "sam_test", password: "lange zin met paard 42", isAtLeast16: true)
        XCTAssertEqual(result.id, samID)
        XCTAssertEqual(tokens.load()?.accessToken, "A1")
    }

    func testRegisterErrorsAreMapped() async throws {
        StubURLProtocol.handler = { _ in (400, [:], self.json(#"{"code":"age_requirement","message":"16+"}"#)) }
        do {
            _ = try await api.register(username: "sam_test", password: "lange zin met paard 42", isAtLeast16: false)
            XCTFail("verwacht fout")
        } catch {
            XCTAssertEqual(error as? SocialError, .ageRequirement)
        }
        StubURLProtocol.handler = { _ in (409, [:], self.json(#"{"code":"username_taken","message":"bezet"}"#)) }
        do {
            _ = try await api.register(username: "sam_test", password: "lange zin met paard 42", isAtLeast16: true)
            XCTFail("verwacht fout")
        } catch {
            XCTAssertEqual(error as? SocialError, .usernameTaken)
        }
        StubURLProtocol.handler = { _ in (429, ["Retry-After": "120"], self.json(#"{"code":"rate_limited","message":"rustig"}"#)) }
        do {
            _ = try await api.register(username: "sam_test", password: "lange zin met paard 42", isAtLeast16: true)
            XCTFail("verwacht fout")
        } catch {
            XCTAssertEqual(error as? SocialError, .rateLimited(retryAfter: 120))
        }
    }

    func testExpiredJWTIsRefreshedOnceAndRetried() async throws {
        try tokens.save(StoredSession(accessToken: "OUD", refreshToken: "R1", me: me))
        StubURLProtocol.handler = { request in
            switch (request.url!.path, request.value(forHTTPHeaderField: "Authorization")) {
            case ("/rest/v1/rpc/get_friends", "Bearer OUD"):
                return (401, [:], self.json(#"{"code":"PGRST303","message":"JWT expired","details":null,"hint":null}"#))
            case ("/auth/v1/token", nil):
                XCTAssertEqual(request.url!.query, "grant_type=refresh_token")
                XCTAssertEqual(self.body(request)["refresh_token"] as? String, "R1")
                return (200, [:], self.tokenJSON("NIEUW", "R2"))
            case ("/rest/v1/rpc/get_friends", "Bearer NIEUW"):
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
        XCTAssertEqual(tokens.load()?.me.id, samID, "profiel blijft bewaard")
        XCTAssertEqual(StubURLProtocol.requests.count, 3)
    }

    func testRevokedRefreshTokenSignsOut() async throws {
        try tokens.save(StoredSession(accessToken: "OUD", refreshToken: "INGETROKKEN", me: me))
        StubURLProtocol.handler = { request in
            if request.url!.path == "/auth/v1/token" {
                return (400, [:], self.json(#"{"code":400,"error_code":"refresh_token_already_used","msg":"Invalid Refresh Token"}"#))
            }
            return (401, [:], self.json(#"{"code":"PGRST303","message":"JWT expired"}"#))
        }
        do {
            _ = try await api.friends()
            XCTFail("verwacht unauthorized")
        } catch {
            XCTAssertEqual(error as? SocialError, .unauthorized)
        }
        XCTAssertNil(tokens.load(), "tokens moeten weg na een ingetrokken sessie")
    }

    func testRateLimitedRefreshKeepsSession() async throws {
        try tokens.save(StoredSession(accessToken: "OUD", refreshToken: "R1", me: me))
        StubURLProtocol.handler = { request in
            if request.url!.path == "/auth/v1/token" {
                return (429, ["Retry-After": "60"], self.json(#"{"code":429,"error_code":"over_request_rate_limit","msg":"Too many requests"}"#))
            }
            return (401, [:], self.json(#"{"code":"PGRST303","message":"JWT expired"}"#))
        }
        do {
            _ = try await api.friends()
            XCTFail("verwacht rateLimited")
        } catch {
            XCTAssertEqual(error as? SocialError, .rateLimited(retryAfter: 60))
        }
        XCTAssertEqual(tokens.load()?.refreshToken, "R1", "een tijdelijke fout mag niemand uitloggen")
    }

    func testOfflineKeepsSession() async throws {
        try tokens.save(StoredSession(accessToken: "A", refreshToken: "R", me: me))
        StubURLProtocol.handler = { _ in throw URLError(.notConnectedToInternet) }
        do {
            _ = try await api.friends()
            XCTFail("verwacht offline")
        } catch {
            XCTAssertEqual(error as? SocialError, .offline)
        }
        XCTAssertNotNil(tokens.load())
    }

    func testSharingPatchesOwnSettingsRow() async throws {
        try tokens.save(StoredSession(accessToken: "A", refreshToken: "R", me: me))
        StubURLProtocol.handler = { request in
            switch request.url!.path {
            case "/rest/v1/account_settings":
                XCTAssertEqual(request.httpMethod, "PATCH")
                XCTAssertEqual(request.url!.query, "user_id=eq.6f1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a11")
                let body = self.body(request)
                XCTAssertEqual(Set(body.keys), ["share_focus_minutes", "share_xp", "share_streak"])
                XCTAssertEqual(body["share_xp"] as? Bool, false)
                return (204, [:], Data())
            case "/rest/v1/rpc/get_me": return (200, [:], self.json(self.meJSON))
            default: return (500, [:], Data())
            }
        }
        let result = try await api.updateSharing(SharingSettings(focusMinutes: true, xp: false, streak: false))
        XCTAssertTrue(result.sharing.focusMinutes)
    }

    func testStatsUploadUsesRPCParameters() async throws {
        try tokens.save(StoredSession(accessToken: "A", refreshToken: "R", me: me))
        StubURLProtocol.handler = { request in
            XCTAssertEqual(request.url!.path, "/rest/v1/rpc/upload_stats")
            XCTAssertEqual(request.httpMethod, "POST")
            let body = self.body(request)
            XCTAssertEqual(Set(body.keys), ["p_time_zone", "p_days", "p_total_focus_minutes"])
            XCTAssertEqual(body["p_total_focus_minutes"] as? Int, 30)
            return (204, [:], Data())
        }
        let stats = LeaderboardStats(timeZone: "Europe/Amsterdam", days: [.init(date: "2026-12-05", focusMinutes: 30)],
                                     totalFocusMinutes: 30, xp: 30, streak: 3)
        try await api.uploadStats(StatsUpload.make(from: stats, sharing: SharingSettings(focusMinutes: true)))
    }

    func testFriendRequestResults() async throws {
        try tokens.save(StoredSession(accessToken: "A", refreshToken: "R", me: me))
        StubURLProtocol.handler = { request in
            XCTAssertEqual(self.body(request)["p_username"] as? String, "noor")
            return (200, [:], self.json(#"{"status":"friends","friend":{"user":{"id":"7a1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a22","username":"noor"},"since":"2026-12-05T14:00:00.123456+00:00"}}"#))
        }
        guard case let .friends(friend) = try await api.sendFriendRequest(username: "noor") else { return XCTFail("verwacht vrienden") }
        XCTAssertEqual(friend.user.username, "noor")

        StubURLProtocol.handler = { _ in
            (201, [:], self.json(#"{"status":"pending","request":{"id":"8a1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a33","from":{"id":"6f1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a11","username":"sam_test"},"to":{"id":"7a1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a22","username":"noor"},"createdAt":"2026-12-05T14:00:00+00:00"}}"#))
        }
        guard case .requested = try await api.sendFriendRequest(username: "noor") else { return XCTFail("verwacht open verzoek") }

        StubURLProtocol.handler = { _ in (409, [:], self.json(#"{"code":"friend_limit","message":"max"}"#)) }
        do {
            _ = try await api.sendFriendRequest(username: "noor")
            XCTFail("verwacht fout")
        } catch {
            XCTAssertEqual(error as? SocialError, .friendLimit)
        }
    }

    func testLeaderboardRPC() async throws {
        try tokens.save(StoredSession(accessToken: "A", refreshToken: "R", me: me))
        StubURLProtocol.handler = { request in
            let body = self.body(request)
            XCTAssertEqual(body["p_period"] as? String, "week")
            XCTAssertEqual(body["p_metric"] as? String, "focusMinutes")
            return (200, [:], self.json("""
            {"period":"week","metric":"focusMinutes","startsOn":"2026-11-30","updatedAt":"2026-12-05T18:41:03.285302+00:00",
             "entries":[{"rank":1,"user":{"id":"6f1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a11","username":"sam_test"},"value":340,"isMe":true}]}
            """))
        }
        let board = try await api.leaderboard(period: .week, metric: .focusMinutes)
        XCTAssertEqual(board.entries.first?.value, 340)
    }

    func testChangePasswordSignsInAgain() async throws {
        try tokens.save(StoredSession(accessToken: "A", refreshToken: "R", me: me))
        StubURLProtocol.handler = { request in
            switch request.url!.path {
            case "/functions/v1/change-password":
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer A")
                return (200, [:], self.json(#"{"status":"changed"}"#))
            case "/auth/v1/token":
                XCTAssertEqual(self.body(request)["email"] as? String, "6f1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a11@users.focusblok.invalid")
                XCTAssertEqual(self.body(request)["password"] as? String, "nieuwe lange zin 77")
                return (200, [:], self.tokenJSON("A2", "R2"))
            case "/rest/v1/rpc/get_me": return (200, [:], self.json(self.meJSON))
            default: return (500, [:], Data())
            }
        }
        try await api.changePassword(current: "lange zin met paard 42", new: "nieuwe lange zin 77")
        XCTAssertEqual(tokens.load()?.accessToken, "A2")
    }

    func testDeleteAccountWrongPasswordKeepsSession() async throws {
        try tokens.save(StoredSession(accessToken: "A", refreshToken: "R", me: me))
        StubURLProtocol.handler = { _ in (401, [:], self.json(#"{"code":"invalid_credentials","message":"fout"}"#)) }
        do {
            try await api.deleteAccount(password: "fout fout fout")
            XCTFail("verwacht fout")
        } catch {
            XCTAssertEqual(error as? SocialError, .invalidCredentials)
        }
        XCTAssertNotNil(tokens.load(), "fout wachtwoord is geen reden om uit te loggen")
        XCTAssertEqual(StubURLProtocol.requests.count, 1, "geen token-refresh bij een fout wachtwoord")

        StubURLProtocol.handler = { request in
            XCTAssertEqual(request.url!.path, "/functions/v1/delete-account")
            return (204, [:], Data())
        }
        try await api.deleteAccount(password: "lange zin met paard 42")
        XCTAssertNil(tokens.load())
    }

    func testLogoutEverywhereUsesGlobalScope() async throws {
        try tokens.save(StoredSession(accessToken: "A", refreshToken: "R", me: me))
        StubURLProtocol.handler = { request in
            XCTAssertEqual(request.url!.path, "/auth/v1/logout")
            XCTAssertEqual(request.url!.query, "scope=global")
            return (204, [:], Data())
        }
        try await api.logoutEverywhere()
        XCTAssertNil(tokens.load())
    }

    func testBannedAccountIsMapped() async throws {
        try tokens.save(StoredSession(accessToken: "A", refreshToken: "R", me: me))
        StubURLProtocol.handler = { _ in (403, [:], self.json(#"{"code":"account_unavailable","message":"geblokkeerd"}"#)) }
        do {
            _ = try await api.me()
            XCTFail("verwacht fout")
        } catch {
            XCTAssertEqual(error as? SocialError, .accountUnavailable)
        }
    }
}
