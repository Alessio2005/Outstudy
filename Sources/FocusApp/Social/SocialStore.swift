import Foundation
import SwiftUI

/// Toestand van de vriendenfunctie voor de schermen. Inloggen is optioneel: zonder account
/// doet deze klasse niets en werkt de rest van Outstudy gewoon.
@MainActor
final class SocialStore: ObservableObject {
    @Published private(set) var me: Me?
    @Published private(set) var friends: [Friend] = []
    @Published private(set) var requests = FriendRequests()
    @Published private(set) var blocked: [PublicUser] = []
    @Published private(set) var leaderboard: Leaderboard?
    /// Samen: je studiegroepjes en openstaande groepsuitnodigingen.
    @Published var samen = SamenOverview()
    @Published var period: LeaderboardPeriod = .week
    @Published var metric: LeaderboardMetric = .focusMinutes
    @Published private(set) var isLoading = false
    /// Is er in deze sessie al één keer van de server (of uit de cache) geladen? Daarvoor tonen
    /// de schermen een skeleton in plaats van een lege of foutieve toestand.
    @Published private(set) var hasLoaded = false
    @Published private(set) var blockedLoaded = false
    /// Foutmelding om te tonen (bijvoorbeeld "geen verbinding").
    @Published var message: String?
    /// Een uitnodigingscode uit een link die nog verzilverd moet worden (eventueel na inloggen).
    @Published var pendingInviteCode: String?
    /// Een uitnodigingslink wacht op bevestiging. Een link mag nooit zonder tik van de gebruiker vrienden maken.
    @Published var inviteToConfirm: String?
    /// Korte bevestiging buiten het vriendenscherm, bijvoorbeeld na het openen van een uitnodigingslink.
    @Published var notice: String?

    let mode: SocialConfig.Mode
    let api: SocialAPI
    private let cache: SocialCaching
    private var lastSync: Date?
    private var started = false
    /// Ranglijsten per (periode, metric) met het moment van ophalen.
    private var boards: [String: CachedBoard] = [:]

    /// Hooguit zo vaak automatisch cijfers versturen (na een blok wordt altijd direct verstuurd).
    static let syncInterval: TimeInterval = 5 * 60
    /// Zo lang is een opgehaalde ranglijst vers genoeg om niet opnieuw te vragen bij wisselen van
    /// periode of metric. Trek-omlaag en eigen wijzigingen halen altijd opnieuw op.
    static let leaderboardTTL: TimeInterval = 60

    init(api: SocialAPI, mode: SocialConfig.Mode, cache: SocialCaching = MemorySocialCache()) {
        self.api = api
        self.mode = mode
        self.cache = cache
    }

    convenience init() {
        let mode = SocialConfig.mode
        // De demo bewaart niets: elke start begint met dezelfde voorbeeldgegevens.
        self.init(api: SocialConfig.makeAPI(), mode: mode,
                  cache: mode == .demo ? MemorySocialCache() : SocialFileCache())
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
        guard let me else {
            cache.clear()
            return
        }
        // Eerst de laatst bekende gegevens tonen (meteen, ook offline), daarna verversen.
        if let snapshot = cache.load(), snapshot.userID == me.id {
            friends = snapshot.friends
            requests = snapshot.requests
            boards = snapshot.boards
            leaderboard = boards[currentKey]?.board
            hasLoaded = true
        } else {
            cache.clear()
        }
        await reload()
    }

    /// Haalt alles in één keer op: account, vrienden, verzoeken en de getoonde ranglijst gaan
    /// parallel (vier verzoeken tegelijk in plaats van drie en daarna nog één).
    func reload() async {
        guard isSignedIn else { return }
        isLoading = true
        defer { isLoading = false }
        let key = currentKey
        let (period, metric) = (self.period, self.metric)
        async let boardTask = fetchBoard(period: period, metric: metric)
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
            _ = await boardTask
            handle(error)
            return
        }
        switch await boardTask {
        case .success(let board):
            // Vrienden kunnen veranderd zijn: de andere ranglijsten zijn dan verouderd.
            boards = [:]
            store(board, for: key)
        case .failure(let error):
            handle(error)
        }
        guard isSignedIn else { return }   // bijvoorbeeld sessie verlopen tijdens het laden
        hasLoaded = true
        saveSnapshot()
        await loadSamen()
        if let code = pendingInviteCode {
            pendingInviteCode = nil
            inviteToConfirm = code
        }
    }

    /// Toont de ranglijst voor de huidige keuze. Een versie uit de cache verschijnt meteen; is die
    /// ouder dan `leaderboardTTL` (of `force`), dan wordt op de achtergrond ververst.
    func loadLeaderboard(force: Bool = false, now: Date = Date()) async {
        guard isSignedIn else { return }
        let key = currentKey
        if let cached = boards[key] {
            leaderboard = cached.board
            if !force, now.timeIntervalSince(cached.fetchedAt) < Self.leaderboardTTL { return }
        }
        let (period, metric) = (self.period, self.metric)
        do {
            let board = try await api.leaderboard(period: period, metric: metric)
            store(board, for: key, now: now)
            saveSnapshot()
        } catch {
            handle(error)
        }
    }

    /// Na een eigen wijziging (vriend erbij of eraf, delen, naam): alle ranglijsten zijn verouderd.
    private func refreshLeaderboardAfterChange() async {
        boards = [:]
        await loadLeaderboard(force: true)
    }

    private var currentKey: String { LeaderboardKey.make(period, metric) }

    private func fetchBoard(period: LeaderboardPeriod, metric: LeaderboardMetric) async -> Result<Leaderboard, Error> {
        do { return .success(try await api.leaderboard(period: period, metric: metric)) } catch { return .failure(error) }
    }

    private func store(_ board: Leaderboard, for key: String, now: Date = Date()) {
        boards[key] = CachedBoard(board: board, fetchedAt: now)
        // Alleen tonen als de gebruiker intussen niet naar een andere ranglijst is gewisseld.
        if key == currentKey { leaderboard = board }
    }

    private func saveSnapshot() {
        guard let me else { return }
        cache.save(SocialSnapshot(userID: me.id, me: me, friends: friends, requests: requests, boards: boards))
    }

    func loadBlocked() async {
        guard isSignedIn else { return }
        do {
            blocked = try await api.blockedUsers()
            blockedLoaded = true
        } catch {
            handle(error)
        }
    }

    // MARK: Account

    /// Er is (nog) geen e-mailadres en dus geen wachtwoordherstel: de app zegt dat bij registreren.
    func register(username: String, password: String, isAtLeast16: Bool) async throws {
        me = try await api.register(username: SocialValidation.normalizedUsername(username), password: password,
                                    isAtLeast16: isAtLeast16)
        await reload()
    }

    func login(username: String, password: String) async throws {
        me = try await api.login(username: SocialValidation.normalizedUsername(username), password: password)
        await reload()
    }

    /// Inloggen of aanmelden met Apple of Google. Zonder `signup` en zonder bestaand account komt
    /// `SocialError.signupRequired`: de app vraagt dan eerst een gebruikersnaam.
    func socialLogin(_ credential: SocialCredential, signup: SocialSignup? = nil) async throws {
        var signup = signup
        if var s = signup { s.username = SocialValidation.normalizedUsername(s.username); signup = s }
        do {
            me = try await api.socialLogin(credential, signup: signup)
        } catch SocialError.invalidCredentials {
            // Een verlopen of ongeldig token, geen verkeerd wachtwoord.
            throw SocialLoginError.failed
        }
        await reload()
    }

    func logoutEverywhere() async throws {
        try await api.logoutEverywhere()
        clearLocalState()
    }

    /// Schrijft de export van de server naar een tijdelijk bestand om te delen.
    func exportFile() async throws -> URL {
        let data = try await api.exportData()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Outstudy-account-export.json")
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }

    func removeExportFile() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Outstudy-account-export.json")
        try? FileManager.default.removeItem(at: url)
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

    /// Verwijdert een Apple- of Google-account, bevestigd met een verse login bij dezelfde aanbieder.
    func deleteAccount(confirmedWith credential: SocialCredential) async throws {
        do {
            try await api.deleteAccount(confirmedWith: credential)
        } catch SocialError.invalidCredentials {
            throw SocialLoginError.failed
        }
        clearLocalState()
    }

    func changePassword(current: String, new: String) async throws {
        try await api.changePassword(current: current, new: new)
    }

    func updateUsername(_ username: String) async throws {
        me = try await api.changeUsername(SocialValidation.normalizedUsername(username))
        await refreshLeaderboardAfterChange()
    }

    /// Past aan wat je deelt. Wat je uitzet, wordt op de server gewist.
    func updateSharing(_ sharing: SharingSettings, stats: LeaderboardStats) async throws {
        me = try await api.updateSharing(sharing)
        await syncStats(stats, force: true)
        await refreshLeaderboardAfterChange()
    }

    // MARK: Cijfers delen

    /// Stuurt de gedeelde cijfers naar de server. Doet niets zonder account of als je niets deelt.
    func syncStats(_ stats: LeaderboardStats, force: Bool = false, now: Date = Date()) async {
        // Niets gedeeld: niets versturen, ook niet bij force en ook geen tijdzone (security S-3).
        guard let me, me.sharing.sharesAnything else { return }
        if !force, let lastSync, now.timeIntervalSince(lastSync) < Self.syncInterval { return }
        let upload = StatsUpload.make(from: stats, sharing: me.sharing)
        if upload.isEmpty || upload.timeZone == nil { return }
        do {
            try await api.uploadStats(upload)
            lastSync = now
            // Je eigen cijfers zijn veranderd: de volgende keer de ranglijst opnieuw ophalen.
            boards = [:]
        } catch SocialError.implausibleStats {
            // De server vond de cijfers onwaarschijnlijk. Stil negeren; de volgende upload probeert het opnieuw.
            lastSync = now
        } catch {
            handle(error, quiet: true)
        }
    }

    // MARK: Vrienden
    //
    // Optimistische UI: de lijst verandert meteen bij een tik. Weigert de server, dan wordt de
    // oude toestand teruggezet en gaat de fout naar het scherm (dat toont hem zoals voorheen).

    /// Geeft true terug als jullie meteen vrienden zijn (de ander had jou al een verzoek gestuurd).
    @discardableResult
    func sendRequest(to username: String) async throws -> Bool {
        let result = try await api.sendFriendRequest(username: SocialValidation.normalizedUsername(username))
        switch result {
        case .requested(let request):
            // Het antwoord bevat het nieuwe verzoek al: geen tweede ronde naar de server nodig.
            if !requests.outgoing.contains(where: { $0.id == request.id }) { requests.outgoing.insert(request, at: 0) }
            saveSnapshot()
            return false
        case .friends(let friend):
            requests.incoming.removeAll { $0.from.id == friend.id }
            requests.outgoing.removeAll { $0.to.id == friend.id }
            addFriend(friend)
            await refreshLeaderboardAfterChange()
            return true
        }
    }

    func redeemInvite(_ code: String) async throws {
        let friend = try await api.redeemInvite(code: SocialValidation.normalizedInviteCode(code))
        addFriend(friend)
        await refreshLeaderboardAfterChange()
    }

    func createInvite() async throws -> Invite {
        try await api.createInvite()
    }

    func accept(_ request: FriendRequest) async throws {
        let before = (friends, requests)
        requests.incoming.removeAll { $0.id == request.id }
        addFriend(Friend(user: request.from, since: Date()))
        do {
            let friend = try await api.acceptRequest(request.id)
            friends.removeAll { $0.id == friend.id }
            addFriend(friend)
        } catch {
            (friends, requests) = before
            throw error
        }
        await refreshLeaderboardAfterChange()
    }

    func decline(_ request: FriendRequest) async throws {
        let before = requests
        requests.incoming.removeAll { $0.id == request.id }
        do { try await api.declineRequest(request.id) } catch { requests = before; throw error }
        saveSnapshot()
    }

    func cancel(_ request: FriendRequest) async throws {
        let before = requests
        requests.outgoing.removeAll { $0.id == request.id }
        do { try await api.cancelRequest(request.id) } catch { requests = before; throw error }
        saveSnapshot()
    }

    func removeFriend(_ user: PublicUser) async throws {
        let before = (friends, leaderboard)
        friends.removeAll { $0.id == user.id }
        removeFromLeaderboard(user)
        do { try await api.removeFriend(user.id) } catch { (friends, leaderboard) = before; throw error }
        await refreshLeaderboardAfterChange()
    }

    private func addFriend(_ friend: Friend) {
        if !friends.contains(where: { $0.id == friend.id }) {
            friends.append(friend)
            friends.sort { $0.user.username < $1.user.username }
        }
    }

    /// Haalt iemand direct uit de getoonde ranglijst (rangen worden bij het verversen herberekend).
    private func removeFromLeaderboard(_ user: PublicUser) {
        leaderboard?.entries.removeAll { $0.user.id == user.id }
    }

    // MARK: Blokkeren en rapporteren

    func block(_ user: PublicUser) async throws {
        let before = (friends, requests, blocked, leaderboard)
        friends.removeAll { $0.id == user.id }
        requests.incoming.removeAll { $0.from.id == user.id }
        requests.outgoing.removeAll { $0.to.id == user.id }
        if !blocked.contains(user) { blocked.append(user) }
        removeFromLeaderboard(user)
        do {
            try await api.block(user.id)
        } catch {
            (friends, requests, blocked, leaderboard) = before
            throw error
        }
        await refreshLeaderboardAfterChange()
    }

    func unblock(_ user: PublicUser) async throws {
        let before = blocked
        blocked.removeAll { $0.id == user.id }
        do { try await api.unblock(user.id) } catch { blocked = before; throw error }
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
            inviteToConfirm = code
        } else {
            pendingInviteCode = code
            notice = L("Je hebt een uitnodiging gekregen. Ga naar Samen om een account te maken of in te loggen.")
        }
        return true
    }

    /// De gebruiker bevestigde de uitnodiging uit een link.
    func confirmInvite() {
        guard let code = inviteToConfirm else { return }
        inviteToConfirm = nil
        Task {
            do {
                let before = Set(friends.map(\.id))
                try await redeemInvite(code)
                let name = friends.first { !before.contains($0.id) }?.user.username
                notice = name.map { L("Je bent nu vrienden met \($0).") } ?? L("Uitnodiging geaccepteerd.")
            } catch {
                notice = error.localizedDescription
            }
        }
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
        blockedLoaded = false
        leaderboard = nil
        samen = SamenOverview()
        boards = [:]
        hasLoaded = false
        lastSync = nil
        cache.clear()
    }
}

extension AppStore {
    /// Het enige wat naar de vriendenserver mag (compliance-eis C-1): alleen eigen timergegevens van afgeronde
    /// blokken en de streak. Geen pogingen, geen profiel-XP, geen taken.
    var leaderboardStats: LeaderboardStats {
        LeaderboardStats.make(from: sessions, streak: currentStreak)
    }
}
