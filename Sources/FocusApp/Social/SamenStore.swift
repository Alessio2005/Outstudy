import Foundation

/// Samen: studiegroepjes, groepsdoel en "nu aan het studeren". Alles is optioneel; zonder account of zonder
/// groepje doet dit niets en gaat er niets naar de server.
extension SocialStore {
    func loadSamen() async {
        guard isSignedIn else { return }
        #if DEBUG
        if isDemo, let mock = api as? MockSocialAPI, let id = me?.id { mock.seedDemoGroup(for: id) }
        #endif
        do {
            samen = try await api.samen()
        } catch {
            handle(error, quiet: true)
        }
    }

    @discardableResult
    func createGroup(name: String, goalMinutes: Int, shareLive: Bool) async throws -> StudyGroup {
        let group = try await api.createGroup(name: name, weeklyGoalMinutes: goalMinutes, shareLive: shareLive)
        await loadSamen()
        return group
    }

    func updateGroup(_ group: StudyGroup, name: String?, goalMinutes: Int?) async throws {
        _ = try await api.updateGroup(group.id, name: name, weeklyGoalMinutes: goalMinutes)
        await loadSamen()
    }

    func invite(_ user: PublicUser, to group: StudyGroup) async throws {
        _ = try await api.inviteToGroup(group.id, userID: user.id)
        await loadSamen()
    }

    /// Accepteren zet ook je focustijd delen aan als dat nog uit stond: zonder minuten telt je groepsdoel niet.
    /// De app vraagt dat vooraf in het accepteerscherm.
    func respond(to invite: GroupInvite, accept: Bool, shareLive: Bool, shareMinutes: Bool, stats: LeaderboardStats) async throws {
        try await api.respondToGroupInvite(invite.group.id, accept: accept, shareLive: shareLive)
        if accept, shareMinutes, !sharing.focusMinutes {
            var newSharing = sharing
            newSharing.focusMinutes = true
            try await updateSharing(newSharing, stats: stats)
        }
        await loadSamen()
    }

    /// Zelf weggaan.
    func leave(_ group: StudyGroup) async throws {
        try await api.removeFromGroup(group.id, userID: nil)
        await loadSamen()
    }

    /// Uitnodiging intrekken, of als eigenaar iemand uit het groepje halen.
    func remove(_ member: GroupMember, from group: StudyGroup) async throws {
        try await api.removeFromGroup(group.id, userID: member.user.id)
        await loadSamen()
    }

    func setLive(_ on: Bool, in group: StudyGroup) async throws {
        try await api.setGroupLive(group.id, shareLive: on)
        await loadSamen()
    }

    /// Vrienden die je nog in dit groepje kunt uitnodigen.
    func invitableFriends(for group: StudyGroup) -> [Friend] {
        let taken = Set(group.members.map(\.id))
        return friends.filter { !taken.contains($0.id) }
    }

    // MARK: Presence

    /// Bij de start van een blok. Alleen als je in een groepje zit waar je "nu aan het studeren" deelt.
    func blockStarted(minutes: Int) async {
        guard isSignedIn, samen.sharesLiveAnywhere else { return }
        do { try await api.startStudying(minutes: minutes) } catch { handle(error, quiet: true) }
    }

    /// Bij het einde of stoppen van een blok. Altijd, zodat er nooit een oude status blijft hangen.
    func blockEnded() async {
        guard isSignedIn, !samen.groups.isEmpty else { return }
        do { try await api.stopStudying() } catch { handle(error, quiet: true) }
    }
}
