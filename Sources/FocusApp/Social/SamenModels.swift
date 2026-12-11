import Foundation

// Samen: studiegroepjes met een groepsdoel van de week en "nu aan het studeren".
// Volgt docs/supabase-contract.md › Samen en de migratie 20261207180000_samen_study_groups.sql.
// Gedeeld binnen een groepje: gebruikersnaam, focusminuten van deze week (alleen als je focustijd deelt) en,
// per groepje aan te zetten, tot wanneer je blok loopt. Nooit gezondheidsdata, Schermtijd, taken of vakken.

/// Iemand in een groepje, zoals jij die ziet.
struct GroupMember: Codable, Equatable, Identifiable {
    enum Role: String, Codable { case owner, member }
    enum Status: String, Codable { case invited, active }

    var user: PublicUser
    var role: Role
    var status: Status
    /// Focusminuten deze week; `nil` als deze persoon zijn focustijd niet deelt (of nog niet geaccepteerd heeft).
    var weekMinutes: Int?
    /// Gevuld als deze persoon nu een blok doet en dat met dit groepje deelt.
    var studyingUntil: Date?
    /// Alleen voor jezelf: deel je in dit groepje dat je nu studeert?
    var shareLive: Bool?
    var isMe: Bool

    var id: UUID { user.id }
    var isStudying: Bool { studyingUntil.map { $0 > Date() } ?? false }
}

struct StudyGroup: Codable, Equatable, Identifiable {
    var id: UUID
    var name: String
    var weeklyGoalMinutes: Int
    /// Maandag van deze week (`yyyy-MM-dd`).
    var weekStartsOn: String?
    /// Som van de gedeelde focusminuten deze week.
    var weekMinutes: Int
    var members: [GroupMember]
    /// Leden die je niet ziet (geblokkeerd, of door de beheerder geschorst). Tellen niet mee in het totaal.
    var hiddenMembers: Int
    var createdAt: Date?

    /// Hooguit 4 plekken, leden en openstaande uitnodigingen samen.
    static let maxSeats = 4
    /// Standaard groepsdoel: samen 40 uur per week.
    static let defaultGoalMinutes = 40 * 60
    static let goalRange = 60...6720
    static let nameMax = 30

    var me: GroupMember? { members.first(where: \.isMe) }
    var isOwner: Bool { me?.role == .owner }
    var activeMembers: [GroupMember] { members.filter { $0.status == .active } }
    var invited: [GroupMember] { members.filter { $0.status == .invited } }
    var studyingNow: [GroupMember] { activeMembers.filter(\.isStudying) }
    /// Deel jij in dit groepje "nu aan het studeren"?
    var sharesLive: Bool { me?.shareLive ?? false }
    var openSeats: Int { max(Self.maxSeats - members.count - hiddenMembers, 0) }
    var progress: Double {
        guard weeklyGoalMinutes > 0 else { return 0 }
        return min(Double(weekMinutes) / Double(weeklyGoalMinutes), 1)
    }
}

struct GroupInvite: Codable, Equatable, Identifiable {
    struct Summary: Codable, Equatable {
        var id: UUID
        var name: String
        var weeklyGoalMinutes: Int
        var memberCount: Int
    }

    var group: Summary
    var invitedBy: PublicUser?
    var createdAt: Date
    var id: UUID { group.id }
}

/// Alles voor de tab Samen in één antwoord (`rpc/get_samen`).
struct SamenOverview: Codable, Equatable {
    var groups: [StudyGroup] = []
    var invites: [GroupInvite] = []

    /// Iedereen uit je groepjes die nu studeert (zonder dubbelen en zonder jezelf).
    var studyingNow: [GroupMember] {
        var seen = Set<UUID>()
        return groups.flatMap(\.studyingNow).filter { !$0.isMe && seen.insert($0.id).inserted }
    }

    /// Deel je met minstens één groepje dat je nu studeert?
    var sharesLiveAnywhere: Bool { groups.contains(where: \.sharesLive) }
}

/// Wanneer de app voorstelt om een vriend uit te nodigen: na het derde afgeronde blok en aan het eind van een
/// seizoen. Elk moment hooguit één keer.
enum SamenInviteMoment: String {
    case thirdBlock
    case seasonEnd

    private var key: String { "samen.inviteShown.\(rawValue)" }

    var alreadyShown: Bool { UserDefaults.standard.bool(forKey: key) }
    func markShown() { UserDefaults.standard.set(true, forKey: key) }

    /// Na precies het derde afgeronde blok.
    static func shouldShowAfterBlock(completedCount: Int) -> Bool {
        completedCount == 3 && !SamenInviteMoment.thirdBlock.alreadyShown
    }
}

enum SamenFormat {
    /// "12 u 30 min", "45 min".
    static func minutes(_ value: Int) -> String { LeaderboardMetric.focusMinutes.format(value) }

    /// Groepsdoel in hele uren: "40 uur".
    static func goal(_ minutes: Int) -> String { L("\(minutes / 60) uur", comment: "Groepsdoel in uren") }
}
