import Foundation

/// Een nepserver in het geheugen. Gebruikt voor de demo (zolang er geen echte server is), voor
/// SwiftUI-previews en in de tests. Er gaat niets over het netwerk en niets wordt op schijf bewaard.
/// Wachtwoorden staan hier gewoon in het geheugen; dat mag alleen omdat dit een nepserver is.
final class MockSocialAPI: SocialAPI {
    struct Account {
        var me: Me
        var password: String
        var stats = StatsUpload(timeZone: "Europe/Amsterdam")
    }

    private(set) var accounts: [UUID: Account] = [:]
    private(set) var friendships: [UUID: [UUID: Date]] = [:]
    private(set) var requests: [FriendRequest] = []
    private(set) var blocks: [UUID: Set<UUID>] = [:]
    private(set) var reports: [(from: UUID, about: UUID, reason: ReportReason)] = []
    private(set) var invites: [String: UUID] = [:]
    private(set) var currentUserID: UUID?
    /// Laatst ontvangen upload (voor tests).
    private(set) var lastUpload: StatsUpload?
    /// Zet op een fout om netwerkproblemen na te bootsen.
    var failNextCall: SocialError?
    private let delay: UInt64

    init(delayMilliseconds: UInt64 = 0) {
        delay = delayMilliseconds * 1_000_000
    }

    /// Een nepserver met drie voorbeeldvrienden die al cijfers delen. Ze worden vrienden zodra je een account maakt.
    static func demo() -> MockSocialAPI {
        let api = MockSocialAPI(delayMilliseconds: 300)
        api.seedDemoFriends = true
        return api
    }

    private var seedDemoFriends = false

    // MARK: Hulpjes

    private func pause() async throws {
        if delay > 0 { try? await Task.sleep(nanoseconds: delay) }
        if let error = failNextCall {
            failNextCall = nil
            throw error
        }
    }

    private func requireUser() throws -> UUID {
        guard let id = currentUserID, accounts[id] != nil else { throw SocialError.unauthorized }
        return id
    }

    private func publicUser(_ id: UUID) -> PublicUser? {
        accounts[id].map { PublicUser(id: id, username: $0.me.username) }
    }

    private func isBlocked(_ a: UUID, _ b: UUID) -> Bool {
        blocks[a, default: []].contains(b) || blocks[b, default: []].contains(a)
    }

    private func makeFriends(_ a: UUID, _ b: UUID, at date: Date = Date()) {
        friendships[a, default: [:]][b] = date
        friendships[b, default: [:]][a] = date
        requests.removeAll { ($0.from.id == a && $0.to.id == b) || ($0.from.id == b && $0.to.id == a) }
    }

    @discardableResult
    func addUser(username: String, email: String? = nil, password: String = "geheim-wachtwoord", sharing: SharingSettings = SharingSettings(), stats: StatsUpload? = nil) -> UUID {
        let id = UUID()
        var account = Account(me: Me(id: id, username: username, email: email ?? "\(username)@example.com", pendingEmail: nil,
                                     emailVerified: true, hasPassword: true, appleLinked: false, createdAt: Date(),
                                     timeZone: "Europe/Amsterdam", sharing: sharing), password: password)
        if let stats { account.stats = stats }
        accounts[id] = account
        return id
    }

    private func seedDemo(for me: UUID) {
        guard seedDemoFriends else { return }
        seedDemoFriends = false
        let all = SharingSettings(focusMinutes: true, xp: true, streak: true)
        /// Minuten per dag, vandaag eerst. Totaal = focus-XP = de opgetelde minuten plus wat ouder is.
        func stats(_ minutes: [Int], older: Int, streak: Int) -> StatsUpload {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy-MM-dd"
            let days = minutes.enumerated().compactMap { pair -> StatsUpload.Day? in
                guard pair.element > 0, let day = Calendar.current.date(byAdding: .day, value: -pair.offset, to: Date()) else { return nil }
                return StatsUpload.Day(date: formatter.string(from: day), focusMinutes: pair.element)
            }
            let total = minutes.reduce(0, +) + older
            return StatsUpload(timeZone: TimeZone.current.identifier, days: days, totalFocusMinutes: total, xp: total, streak: streak)
        }
        let noor = addUser(username: "noor", sharing: all, stats: stats([90, 120, 45, 0, 60, 150, 30, 75], older: 1880, streak: 9))
        let daan = addUser(username: "daan.studeert", sharing: SharingSettings(focusMinutes: true, xp: false, streak: true),
                           stats: stats([30, 0, 50, 25, 0, 40], older: 300, streak: 2))
        let lisa = addUser(username: "lisa_w", sharing: all, stats: stats([0, 200, 100, 90, 120], older: 3390, streak: 0))
        makeFriends(me, noor)
        makeFriends(me, daan)
        let request = FriendRequest(id: UUID(), from: publicUser(lisa)!, to: publicUser(me)!, createdAt: Date())
        requests.append(request)
    }

    // MARK: Account

    func storedSession() async -> Me? {
        currentUserID.flatMap { accounts[$0]?.me }
    }

    func register(username: String, password: String, email: String?, isAtLeast16: Bool) async throws -> Me {
        try await pause()
        guard isAtLeast16 else { throw SocialError.ageRequirement }
        if let email, let problem = SocialValidation.emailProblem(email) { throw SocialError.validation(field: "email", message: problem) }
        if let problem = SocialValidation.passwordProblem(password) { throw SocialError.validation(field: "password", message: problem) }
        if let problem = SocialValidation.usernameProblem(username) { throw SocialError.validation(field: "username", message: problem) }
        if UsernameFilter.problem(username) != nil { throw SocialError.usernameNotAllowed }
        let name = SocialValidation.normalizedUsername(username)
        if accounts.values.contains(where: { $0.me.username == name }) { throw SocialError.usernameTaken }
        let id = addUser(username: name, email: nil, password: password)
        // Net als de echte server: het adres wacht op de verificatielink.
        accounts[id]!.me.email = nil
        accounts[id]!.me.pendingEmail = email
        accounts[id]!.me.emailVerified = false
        currentUserID = id
        seedDemo(for: id)
        return accounts[id]!.me
    }

    func login(identifier: String, password: String) async throws -> Me {
        try await pause()
        let key = identifier.trimmingCharacters(in: .whitespaces).lowercased()
        guard let account = accounts.values.first(where: {
            ($0.me.email?.lowercased() == key || $0.me.username == key) && $0.password == password
        }) else {
            throw SocialError.invalidCredentials
        }
        currentUserID = account.me.id
        return account.me
    }

    func logout() async {
        currentUserID = nil
    }

    func logoutEverywhere() async throws {
        try await pause()
        _ = try requireUser()
        currentUserID = nil
    }

    func requestPasswordReset(email: String) async throws {
        try await pause()
    }

    func resendEmailVerification() async throws {
        try await pause()
        _ = try requireUser()
    }

    func exportData() async throws -> Data {
        try await pause()
        let id = try requireUser()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        struct Export: Encodable { var me: Me; var friends: [String]; var blocked: [String] }
        let export = Export(me: accounts[id]!.me,
                            friends: friendships[id, default: [:]].keys.compactMap { accounts[$0]?.me.username },
                            blocked: blocks[id, default: []].compactMap { accounts[$0]?.me.username })
        return try encoder.encode(export)
    }

    func me() async throws -> Me {
        try await pause()
        return accounts[try requireUser()]!.me
    }

    func updateMe(username: String?, email: String?, sharing: SharingSettings?) async throws -> Me {
        try await pause()
        let id = try requireUser()
        if let username {
            if let problem = SocialValidation.usernameProblem(username) { throw SocialError.validation(field: "username", message: problem) }
            if UsernameFilter.problem(username) != nil { throw SocialError.usernameNotAllowed }
            let name = SocialValidation.normalizedUsername(username)
            if accounts.contains(where: { $0.key != id && $0.value.me.username == name }) { throw SocialError.usernameTaken }
            accounts[id]!.me.username = name
        }
        if let email {
            if let problem = SocialValidation.emailProblem(email) { throw SocialError.validation(field: "email", message: problem) }
            accounts[id]!.me.pendingEmail = email
        }
        if let sharing {
            accounts[id]!.me.sharing = sharing
            // Wat niet meer gedeeld wordt, wordt gewist.
            if !sharing.focusMinutes { accounts[id]!.stats.days = nil; accounts[id]!.stats.totalFocusMinutes = nil }
            if !sharing.xp { accounts[id]!.stats.xp = nil }
            if !sharing.streak { accounts[id]!.stats.streak = nil }
        }
        return accounts[id]!.me
    }

    func changePassword(current: String, new: String) async throws {
        try await pause()
        let id = try requireUser()
        guard accounts[id]!.password == current else { throw SocialError.invalidCredentials }
        if let problem = SocialValidation.passwordProblem(new) { throw SocialError.validation(field: "newPassword", message: problem) }
        accounts[id]!.password = new
    }

    func deleteAccount(password: String) async throws {
        try await pause()
        let id = try requireUser()
        guard accounts[id]!.password == password else { throw SocialError.invalidCredentials }
        accounts[id] = nil
        friendships[id] = nil
        for key in friendships.keys { friendships[key]?[id] = nil }
        requests.removeAll { $0.from.id == id || $0.to.id == id }
        blocks[id] = nil
        invites = invites.filter { $0.value != id }
        currentUserID = nil
    }

    func uploadStats(_ stats: StatsUpload) async throws {
        try await pause()
        let id = try requireUser()
        let sharing = accounts[id]!.me.sharing
        lastUpload = stats
        var stored = accounts[id]!.stats
        stored.timeZone = stats.timeZone
        if sharing.focusMinutes, let days = stats.days { stored.days = days; stored.totalFocusMinutes = stats.totalFocusMinutes }
        if sharing.xp, let xp = stats.xp { stored.xp = xp }
        if sharing.streak, let streak = stats.streak { stored.streak = streak }
        accounts[id]!.stats = stored
    }

    // MARK: Vrienden

    func lookup(username: String) async throws -> PublicUser {
        try await pause()
        let me = try requireUser()
        let name = SocialValidation.normalizedUsername(username)
        guard let match = accounts.values.first(where: { $0.me.username == name }), !isBlocked(me, match.me.id) else {
            throw SocialError.notFound
        }
        return publicUser(match.me.id)!
    }

    func friends() async throws -> [Friend] {
        try await pause()
        let me = try requireUser()
        return friendships[me, default: [:]].compactMap { id, since in publicUser(id).map { Friend(user: $0, since: since) } }
            .sorted { $0.user.username < $1.user.username }
    }

    func removeFriend(_ userID: UUID) async throws {
        try await pause()
        let me = try requireUser()
        friendships[me]?[userID] = nil
        friendships[userID]?[me] = nil
    }

    func friendRequests() async throws -> FriendRequests {
        try await pause()
        let me = try requireUser()
        return FriendRequests(incoming: requests.filter { $0.to.id == me }, outgoing: requests.filter { $0.from.id == me })
    }

    func sendFriendRequest(username: String) async throws -> FriendRequestResult {
        try await pause()
        let me = try requireUser()
        let name = SocialValidation.normalizedUsername(username)
        guard let target = accounts.values.first(where: { $0.me.username == name })?.me.id, target != me, !isBlocked(me, target) else {
            throw SocialError.notFound
        }
        if friendships[me, default: [:]][target] != nil { throw SocialError.alreadyFriends }
        // Had de ander jou al een verzoek gestuurd, dan zijn jullie meteen vrienden.
        if requests.contains(where: { $0.from.id == target && $0.to.id == me }) {
            makeFriends(me, target)
            return .friends(Friend(user: publicUser(target)!, since: Date()))
        }
        if requests.contains(where: { $0.from.id == me && $0.to.id == target }) { throw SocialError.requestExists }
        let request = FriendRequest(id: UUID(), from: publicUser(me)!, to: publicUser(target)!, createdAt: Date())
        requests.append(request)
        return .requested(request)
    }

    func redeemInvite(code: String) async throws -> Friend {
        try await pause()
        let me = try requireUser()
        guard let owner = invites[SocialValidation.normalizedInviteCode(code)], owner != me, accounts[owner] != nil, !isBlocked(me, owner) else {
            throw SocialError.notFound
        }
        if friendships[me, default: [:]][owner] != nil { throw SocialError.alreadyFriends }
        makeFriends(me, owner)
        return Friend(user: publicUser(owner)!, since: Date())
    }

    func acceptRequest(_ id: UUID) async throws -> Friend {
        try await pause()
        let me = try requireUser()
        guard let request = requests.first(where: { $0.id == id && $0.to.id == me }) else { throw SocialError.notFound }
        makeFriends(me, request.from.id)
        return Friend(user: request.from, since: Date())
    }

    func declineRequest(_ id: UUID) async throws {
        try await pause()
        let me = try requireUser()
        requests.removeAll { $0.id == id && $0.to.id == me }
    }

    func cancelRequest(_ id: UUID) async throws {
        try await pause()
        let me = try requireUser()
        requests.removeAll { $0.id == id && $0.from.id == me }
    }

    func createInvite() async throws -> Invite {
        try await pause()
        let me = try requireUser()
        invites = invites.filter { $0.value != me }
        let alphabet = Array("23456789ABCDEFGHJKMNPQRSTUVWXYZ")
        let code = String((0..<8).map { _ in alphabet.randomElement()! })
        invites[code] = me
        return Invite(code: code, url: URL(string: "focusblok://invite/\(code)")!, expiresAt: Date().addingTimeInterval(7 * 86_400))
    }

    // MARK: Blokkeren en rapporteren

    func blockedUsers() async throws -> [PublicUser] {
        try await pause()
        let me = try requireUser()
        return blocks[me, default: []].compactMap(publicUser).sorted { $0.username < $1.username }
    }

    func block(_ userID: UUID) async throws {
        try await pause()
        let me = try requireUser()
        blocks[me, default: []].insert(userID)
        friendships[me]?[userID] = nil
        friendships[userID]?[me] = nil
        requests.removeAll { ($0.from.id == me && $0.to.id == userID) || ($0.from.id == userID && $0.to.id == me) }
    }

    func unblock(_ userID: UUID) async throws {
        try await pause()
        let me = try requireUser()
        blocks[me]?.remove(userID)
    }

    func report(_ userID: UUID, reason: ReportReason, details: String?) async throws {
        try await pause()
        let me = try requireUser()
        reports.append((from: me, about: userID, reason: reason))
    }

    // MARK: Leaderboard

    func leaderboard(period: LeaderboardPeriod, metric: LeaderboardMetric) async throws -> Leaderboard {
        try await pause()
        let me = try requireUser()
        let cal = Calendar(identifier: .iso8601)
        let today = cal.startOfDay(for: Date())
        var start: Date?
        switch period {
        case .week: start = cal.dateInterval(of: .weekOfYear, for: today)?.start
        case .month: start = cal.dateInterval(of: .month, for: today)?.start
        case .all: start = nil
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let startText = metric.usesPeriod ? start.map(formatter.string(from:)) : nil

        let people = [me] + friendships[me, default: [:]].keys.filter { !isBlocked(me, $0) }
        var scored: [(PublicUser, Int, Bool)] = []
        for id in people {
            guard let account = accounts[id], account.me.sharing.shares(metric) else { continue }
            let value: Int?
            switch metric {
            case .focusMinutes:
                if let startText, period != .all {
                    value = account.stats.days?.filter { $0.date >= startText }.reduce(0) { $0 + $1.focusMinutes }
                } else {
                    value = account.stats.totalFocusMinutes
                }
            case .xp: value = account.stats.xp
            case .streak: value = account.stats.streak
            }
            scored.append((publicUser(id)!, value ?? 0, id == me))
        }
        return Leaderboard(period: period, metric: metric, startsOn: startText,
                           entries: Self.rank(scored), updatedAt: Date())
    }

    /// Gedeelde plaats bij gelijke score: 1, 1, 3.
    static func rank(_ scored: [(PublicUser, Int, Bool)]) -> [LeaderboardEntry] {
        let sorted = scored.sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0.username < $1.0.username }
        var entries: [LeaderboardEntry] = []
        for (index, item) in sorted.enumerated() {
            let rank = index > 0 && sorted[index - 1].1 == item.1 ? entries[index - 1].rank : index + 1
            entries.append(LeaderboardEntry(rank: rank, user: item.0, value: item.1, isMe: item.2))
        }
        return entries
    }
}
