import Foundation
import SwiftUI

/// Toestand van de vriendenfunctie voor de schermen. Inloggen is optioneel: zonder account
/// doet deze klasse niets en werkt de rest van FocusBlok gewoon.
@MainActor
final class SocialStore: ObservableObject {
    @Published private(set) var me: Me?
    @Published private(set) var friends: [Friend] = []
    @Published private(set) var requests = FriendRequests()
    @Published private(set) var blocked: [PublicUser] = []
    @Published private(set) var leaderboard: Leaderboard?
    @Published var period: LeaderboardPeriod = .week
    @Published var metric: LeaderboardMetric = .focusMinutes
    @Published private(set) var isLoading = false
    /// Foutmelding om te tonen (bijvoorbeeld "geen verbinding").
    @Published var message: String?
    /// Een uitnodigingscode uit een link die nog verzilverd moet worden (eventueel na inloggen).
    @Published var pendingInviteCode: String?
    /// Korte bevestiging buiten het vriendenscherm, bijvoorbeeld na het openen van een uitnodigingslink.
    @Published var notice: String?

    let mode: SocialConfig.Mode
    private let api: SocialAPI
    private var lastSync: Date?
    private var started = false

    /// Hooguit zo vaak automatisch cijfers versturen (na een blok wordt altijd direct verstuurd).
    static let syncInterval: TimeInterval = 5 * 60

    init(api: SocialAPI, mode: SocialConfig.Mode) {
        self.api = api
        self.mode = mode
    }

    convenience init() {
        self.init(api: SocialConfig.makeAPI(), mode: SocialConfig.mode)
    }

    var isEnabled: Bool { mode != .disabled }
    var isDemo: Bool { mode == .demo }
    var isSignedIn: Bool { me != nil }
    var sharing: SharingSettings { me?.sharing ?? SharingSettings() }
    var incomingCount: Int { requests.incoming.count }

    // MARK: Laden

    /// Eén keer bij het openen van de app: opgeslagen sessie terughalen.
    func start() async {
        guard isEnabled, !started else { return }
        started = true
        me = await api.storedSession()
        if me != nil { await reload() }
    }

    func reload() async {
        guard isSignedIn else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            async let meTask = api.me()
            async let friendsTask = api.friends()
            async let requestsTask = api.friendRequests()
            let (newMe, newFriends, newRequests) = try await (meTask, friendsTask, requestsTask)
            me = newMe
            friends = newFriends
            requests = newRequests
            message = nil
        } catch {
            handle(error)
            return
        }
        await loadLeaderboard()
        if let code = pendingInviteCode {
            pendingInviteCode = nil
            try? await redeemInvite(code)
        }
    }

    func loadLeaderboard() async {
        guard isSignedIn else { return }
        do {
            leaderboard = try await api.leaderboard(period: period, metric: metric)
        } catch {
            handle(error)
        }
    }

    func loadBlocked() async {
        guard isSignedIn else { return }
        do {
            blocked = try await api.blockedUsers()
        } catch {
            handle(error)
        }
    }

    // MARK: Account

    /// E-mail is optioneel (leeg = geen e-mail). Zonder e-mail kun je je wachtwoord niet herstellen.
    func register(username: String, password: String, email: String, isAtLeast16: Bool) async throws {
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        me = try await api.register(username: SocialValidation.normalizedUsername(username), password: password,
                                    email: email.isEmpty ? nil : email, isAtLeast16: isAtLeast16)
        await reload()
    }

    /// Inloggen met e-mailadres of gebruikersnaam.
    func login(identifier: String, password: String) async throws {
        me = try await api.login(identifier: identifier.trimmingCharacters(in: .whitespacesAndNewlines), password: password)
        await reload()
    }

    func logoutEverywhere() async throws {
        try await api.logoutEverywhere()
        clearLocalState()
    }

    func resendEmailVerification() async throws {
        try await api.resendEmailVerification()
    }

    func updateEmail(_ email: String) async throws {
        me = try await api.updateMe(username: nil, email: email.trimmingCharacters(in: .whitespacesAndNewlines), sharing: nil)
    }

    /// Schrijft de export van de server naar een tijdelijk bestand om te delen.
    func exportFile() async throws -> URL {
        let data = try await api.exportData()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("FocusBlok-account-export.json")
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }

    func removeExportFile() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("FocusBlok-account-export.json")
        try? FileManager.default.removeItem(at: url)
    }

    func requestPasswordReset(email: String) async throws {
        try await api.requestPasswordReset(email: email.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    func logout() async {
        await api.logout()
        clearLocalState()
    }

    /// Verwijdert het account op de server. Lokale studiegegevens blijven staan.
    func deleteAccount(password: String) async throws {
        try await api.deleteAccount(password: password)
        clearLocalState()
    }

    func changePassword(current: String, new: String) async throws {
        try await api.changePassword(current: current, new: new)
    }

    func updateUsername(_ username: String) async throws {
        me = try await api.updateMe(username: SocialValidation.normalizedUsername(username), email: nil, sharing: nil)
        await loadLeaderboard()
    }

    /// Past aan wat je deelt. Wat je uitzet, wordt op de server gewist.
    func updateSharing(_ sharing: SharingSettings, sessions: [(start: Date, minutes: Int)], streak: Int) async throws {
        var sharing = sharing
        sharing.xp = false // XP wordt nooit gedeeld (Family Controls, zie SharingSettings).
        me = try await api.updateMe(username: nil, email: nil, sharing: sharing)
        await syncStats(sessions: sessions, streak: streak, force: true)
        await loadLeaderboard()
    }

    // MARK: Cijfers delen

    /// Stuurt de gedeelde cijfers naar de server. Doet niets zonder account of als je niets deelt.
    func syncStats(sessions: [(start: Date, minutes: Int)], streak: Int, force: Bool = false, now: Date = Date()) async {
        guard let me else { return }
        if !force, let lastSync, now.timeIntervalSince(lastSync) < Self.syncInterval { return }
        let upload = StatsUpload.make(sessions: sessions, streak: streak, sharing: me.sharing, now: now)
        // Niets gedeeld en niets te wissen: niet versturen.
        if !me.sharing.sharesAnything && !force { return }
        do {
            try await api.uploadStats(upload)
            lastSync = now
        } catch {
            handle(error, quiet: true)
        }
    }

    // MARK: Vrienden

    /// Geeft true terug als jullie meteen vrienden zijn (de ander had jou al een verzoek gestuurd).
    @discardableResult
    func sendRequest(to username: String) async throws -> Bool {
        let result = try await api.sendFriendRequest(username: SocialValidation.normalizedUsername(username))
        requests = try await api.friendRequests()
        if case let .friends(friend) = result {
            if !friends.contains(where: { $0.id == friend.id }) { friends.append(friend) }
            await loadLeaderboard()
            return true
        }
        return false
    }

    func redeemInvite(_ code: String) async throws {
        let friend = try await api.redeemInvite(code: SocialValidation.normalizedInviteCode(code))
        if !friends.contains(where: { $0.id == friend.id }) { friends.append(friend) }
        await loadLeaderboard()
    }

    func createInvite() async throws -> Invite {
        try await api.createInvite()
    }

    func accept(_ request: FriendRequest) async throws {
        let friend = try await api.acceptRequest(request.id)
        requests.incoming.removeAll { $0.id == request.id }
        if !friends.contains(where: { $0.id == friend.id }) { friends.append(friend) }
        await loadLeaderboard()
    }

    func decline(_ request: FriendRequest) async throws {
        try await api.declineRequest(request.id)
        requests.incoming.removeAll { $0.id == request.id }
    }

    func cancel(_ request: FriendRequest) async throws {
        try await api.cancelRequest(request.id)
        requests.outgoing.removeAll { $0.id == request.id }
    }

    func removeFriend(_ user: PublicUser) async throws {
        try await api.removeFriend(user.id)
        friends.removeAll { $0.id == user.id }
        await loadLeaderboard()
    }

    // MARK: Blokkeren en rapporteren

    func block(_ user: PublicUser) async throws {
        try await api.block(user.id)
        friends.removeAll { $0.id == user.id }
        requests.incoming.removeAll { $0.from.id == user.id }
        requests.outgoing.removeAll { $0.to.id == user.id }
        if !blocked.contains(user) { blocked.append(user) }
        await loadLeaderboard()
    }

    func unblock(_ user: PublicUser) async throws {
        try await api.unblock(user.id)
        blocked.removeAll { $0.id == user.id }
    }

    func report(_ user: PublicUser, reason: ReportReason, details: String) async throws {
        let trimmed = InputLimits.clean(details, to: SocialValidation.reportDetailsMax)
        try await api.report(user.id, reason: reason, details: trimmed.isEmpty ? nil : trimmed)
    }

    // MARK: Links

    /// Verwerkt focusblok://invite/CODE. Geeft true terug als het een uitnodiging was.
    @discardableResult
    func handle(url: URL) -> Bool {
        guard isEnabled, let code = SocialValidation.inviteCode(from: url) else { return false }
        if isSignedIn {
            Task {
                do {
                    let before = Set(friends.map(\.id))
                    try await redeemInvite(code)
                    let name = friends.first { !before.contains($0.id) }?.user.username
                    notice = name.map { "Je bent nu vrienden met \($0)." } ?? "Uitnodiging geaccepteerd."
                } catch {
                    notice = error.localizedDescription
                }
            }
        } else {
            pendingInviteCode = code
            notice = "Je hebt een uitnodiging gekregen. Ga naar Meer > Vrienden en ranglijst om een account te maken of in te loggen."
        }
        return true
    }

    // MARK: Fouten

    func handle(_ error: Error, quiet: Bool = false) {
        if let error = error as? SocialError, error == .unauthorized {
            clearLocalState()
            message = error.errorDescription
            return
        }
        if !quiet { message = error.localizedDescription }
    }

    private func clearLocalState() {
        removeExportFile()
        me = nil
        friends = []
        requests = FriendRequests()
        blocked = []
        leaderboard = nil
        lastSync = nil
    }
}

extension AppStore {
    /// Alleen startdatum en minuten van afgeronde blokken (FocusBloks eigen timer): precies wat nodig is
    /// voor de gedeelde cijfers. Pogingen en andere Schermtijd-gegevens zitten er niet in.
    var focusMinutesPerSession: [(start: Date, minutes: Int)] {
        sessions.filter(\.completed).map { (start: $0.startedAt, minutes: $0.focusedMinutes) }
    }
}
