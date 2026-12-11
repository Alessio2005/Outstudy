import XCTest
@testable import Focus

// Samen: studiegroepjes, groepsdoel en "nu aan het studeren". De regels zelf zitten op de server
// (supabase/tests/database/samen.test.sql); hier testen we de nepserver, de JSON van het contract en de store.

final class SamenMockTests: XCTestCase {
    private var api: MockSocialAPI!
    private var sam: UUID!
    private var noor: UUID!
    private var daan: UUID!

    override func setUp() async throws {
        api = MockSocialAPI()
        noor = api.addUser(username: "noor", password: "noor-wachtwoord-123",
                           sharing: SharingSettings(focusMinutes: true))
        daan = api.addUser(username: "daan", password: "daan-wachtwoord-123")
        _ = try await api.register(username: "sam_test", password: "lang-genoeg-wachtwoord", isAtLeast16: true)
        sam = try await api.me().id
        // Sam is bevriend met Noor en Daan.
        _ = try await api.sendFriendRequest(username: "noor")
        _ = try await api.sendFriendRequest(username: "daan")
        for name in ["noor", "daan"] {
            _ = try await api.login(username: name, password: "\(name)-wachtwoord-123")
            for request in try await api.friendRequests().incoming { _ = try await api.acceptRequest(request.id) }
        }
        _ = try await api.login(username: "sam_test", password: "lang-genoeg-wachtwoord")
    }

    func testCreateInviteAcceptAndGoal() async throws {
        let group = try await api.createGroup(name: "  Bieb   crew ", weeklyGoalMinutes: 2400, shareLive: true)
        XCTAssertEqual(group.name, "Bieb crew", "spaties worden opgeschoond")
        XCTAssertTrue(group.isOwner)
        XCTAssertTrue(group.sharesLive)

        _ = try await api.inviteToGroup(group.id, userID: noor)
        _ = try await api.login(username: "noor", password: "noor-wachtwoord-123")
        let overview = try await api.samen()
        XCTAssertTrue(overview.groups.isEmpty, "pas lid na accepteren")
        XCTAssertEqual(overview.invites.first?.invitedBy?.username, "sam_test")
        try await api.respondToGroupInvite(group.id, accept: true, shareLive: false)

        let joined = try await api.samen().groups.first
        XCTAssertEqual(joined?.activeMembers.count, 2)
        XCTAssertNil(joined?.members.first { $0.user.username == "sam_test" }?.weekMinutes, "Sam deelt geen focustijd")
        XCTAssertNotNil(joined?.me?.weekMinutes, "Noor deelt focustijd")
    }

    func testOnlyFriendsAndMaxFourSeats() async throws {
        let stranger = api.addUser(username: "mallory")
        let group = try await api.createGroup(name: "Vier", weeklyGoalMinutes: 600, shareLive: false)
        do {
            _ = try await api.inviteToGroup(group.id, userID: stranger)
            XCTFail("alleen vrienden")
        } catch {
            XCTAssertEqual(error as? SocialError, .notFound)
        }
        _ = try await api.inviteToGroup(group.id, userID: noor)
        do {
            _ = try await api.inviteToGroup(group.id, userID: noor)
            XCTFail("dubbel")
        } catch {
            XCTAssertEqual(error as? SocialError, .alreadyMember)
        }
        _ = try await api.inviteToGroup(group.id, userID: daan)
        let full = try await api.samen().groups.first
        XCTAssertEqual(full?.openSeats, 1)
    }

    func testBlockedWordInGroupNameIsRejected() async throws {
        do {
            _ = try await api.createGroup(name: "Tering groep", weeklyGoalMinutes: 600, shareLive: false)
            XCTFail("verwacht groupNameNotAllowed")
        } catch {
            XCTAssertEqual(error as? SocialError, .groupNameNotAllowed)
        }
        _ = try await api.createGroup(name: "Catering studie", weeklyGoalMinutes: 600, shareLive: false)
    }

    func testPresenceOnlyWhenSomeGroupMaySeeIt() async throws {
        try await api.startStudying(minutes: 25)
        XCTAssertNil(api.studyingUntil[sam], "geen groepje: niets bewaren")

        let group = try await api.createGroup(name: "Live", weeklyGoalMinutes: 600, shareLive: false)
        _ = try await api.inviteToGroup(group.id, userID: noor)
        _ = try await api.login(username: "noor", password: "noor-wachtwoord-123")
        try await api.respondToGroupInvite(group.id, accept: true, shareLive: true)
        try await api.startStudying(minutes: 25)

        _ = try await api.login(username: "sam_test", password: "lang-genoeg-wachtwoord")
        let studying = try await api.samen().studyingNow
        XCTAssertEqual(studying.map(\.user.username), ["noor"])

        _ = try await api.login(username: "noor", password: "noor-wachtwoord-123")
        try await api.setGroupLive(group.id, shareLive: false)
        _ = try await api.login(username: "sam_test", password: "lang-genoeg-wachtwoord")
        let after = try await api.samen().studyingNow
        XCTAssertTrue(after.isEmpty, "uitgezet = niet meer zichtbaar")
    }

    func testOwnerLeavingHandsOver() async throws {
        let group = try await api.createGroup(name: "Overdracht", weeklyGoalMinutes: 600, shareLive: false)
        _ = try await api.inviteToGroup(group.id, userID: noor)
        _ = try await api.login(username: "noor", password: "noor-wachtwoord-123")
        try await api.respondToGroupInvite(group.id, accept: true, shareLive: false)
        _ = try await api.login(username: "sam_test", password: "lang-genoeg-wachtwoord")
        try await api.removeFromGroup(group.id, userID: nil)
        let left = try await api.samen().groups
        XCTAssertTrue(left.isEmpty)
        _ = try await api.login(username: "noor", password: "noor-wachtwoord-123")
        let noorsGroups = try await api.samen().groups
        XCTAssertEqual(noorsGroups.first?.isOwner, true)
    }

    func testBlockingHidesMember() async throws {
        let group = try await api.createGroup(name: "Blok", weeklyGoalMinutes: 600, shareLive: false)
        _ = try await api.inviteToGroup(group.id, userID: noor)
        _ = try await api.login(username: "noor", password: "noor-wachtwoord-123")
        try await api.respondToGroupInvite(group.id, accept: true, shareLive: false)
        try await api.block(sam)
        let seen = try await api.samen().groups.first
        XCTAssertEqual(seen?.members.map(\.user.username), ["noor"])
        XCTAssertEqual(seen?.hiddenMembers, 1)
    }
}

final class SamenContractTests: XCTestCase {
    /// Antwoord van rpc/get_samen zoals de migratie het bouwt.
    func testGetSamenDecodes() throws {
        let json = """
        {"groups":[{"id":"5b0d7a3e-8a49-4b55-9a59-0d5f2a1b8c01","name":"Bieb-crew","weeklyGoalMinutes":2400,
          "weekStartsOn":"2026-12-07","weekMinutes":130,"hiddenMembers":0,"createdAt":"2026-12-07T18:41:03.285302+00:00",
          "members":[
            {"user":{"id":"6f1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a11","username":"sam_test"},"role":"owner","status":"active",
             "weekMinutes":null,"studyingUntil":null,"shareLive":true,"isMe":true},
            {"user":{"id":"7f1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a12","username":"noor"},"role":"member","status":"active",
             "weekMinutes":130,"studyingUntil":"2099-12-07T19:05:00+00:00","shareLive":null,"isMe":false},
            {"user":{"id":"8f1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a13","username":"daan"},"role":"member","status":"invited",
             "weekMinutes":null,"studyingUntil":null,"shareLive":null,"isMe":false}]}],
         "invites":[{"group":{"id":"9b0d7a3e-8a49-4b55-9a59-0d5f2a1b8c02","name":"Tentamenweek","weeklyGoalMinutes":3000,
            "memberCount":2},"invitedBy":{"id":"7f1c2c1e-1b7a-4c47-9d0f-0c7a3c2c9a12","username":"noor"},
            "createdAt":"2026-12-07T18:41:03Z"}],
         "updatedAt":"2026-12-07T18:41:03Z"}
        """
        let overview = try SupabaseSocialAPI.decoder.decode(SamenOverview.self, from: Data(json.utf8))
        let group = try XCTUnwrap(overview.groups.first)
        XCTAssertTrue(group.isOwner)
        XCTAssertTrue(group.sharesLive)
        XCTAssertEqual(group.invited.map(\.user.username), ["daan"])
        XCTAssertEqual(group.openSeats, 1)
        XCTAssertEqual(group.progress, 130.0 / 2400.0, accuracy: 0.0001)
        XCTAssertEqual(overview.studyingNow.map(\.user.username), ["noor"])
        XCTAssertEqual(overview.invites.first?.group.name, "Tentamenweek")
    }

    func testNewErrorCodesAreMapped() {
        XCTAssertEqual(SocialError.from(status: 409, code: "group_full", message: nil, field: nil, retryAfter: nil), .groupFull)
        XCTAssertEqual(SocialError.from(status: 409, code: "group_limit", message: nil, field: nil, retryAfter: nil), .groupLimit)
        XCTAssertEqual(SocialError.from(status: 409, code: "already_member", message: nil, field: nil, retryAfter: nil), .alreadyMember)
        XCTAssertEqual(SocialError.from(status: 422, code: "name_not_allowed", message: nil, field: nil, retryAfter: nil),
                       .groupNameNotAllowed)
    }

    func testInviteMomentAfterThirdBlockOnly() {
        UserDefaults.standard.removeObject(forKey: "samen.inviteShown.thirdBlock")
        XCTAssertFalse(SamenInviteMoment.shouldShowAfterBlock(completedCount: 2))
        XCTAssertTrue(SamenInviteMoment.shouldShowAfterBlock(completedCount: 3))
        SamenInviteMoment.thirdBlock.markShown()
        XCTAssertFalse(SamenInviteMoment.shouldShowAfterBlock(completedCount: 3), "hooguit één keer")
        UserDefaults.standard.removeObject(forKey: "samen.inviteShown.thirdBlock")
    }
}
