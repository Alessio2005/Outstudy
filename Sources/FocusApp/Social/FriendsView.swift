import SwiftUI

/// Vrienden en ranglijst. Zonder account zie je uitleg en de keuze om er een te maken;
/// de rest van FocusBlok werkt ook zonder.
struct FriendsView: View {
    @EnvironmentObject private var social: SocialStore
    @EnvironmentObject private var store: AppStore
    @State private var showAddFriend = false
    @State private var authMode: AuthView.Mode?

    var body: some View {
        Group {
            if social.isSignedIn {
                FriendsListView(showAddFriend: $showAddFriend)
            } else {
                SocialWelcomeView(authMode: $authMode)
            }
        }
        .navigationTitle(L("Vrienden"))
        .toolbar {
            if social.isSignedIn {
                ToolbarItem(placement: .primaryAction) {
                    Button { showAddFriend = true } label: {
                        Label("Vriend toevoegen", systemImage: "person.badge.plus")
                    }
                }
                ToolbarItem(placement: .secondaryAction) {
                    NavigationLink { AccountView() } label: {
                        Label("Account", systemImage: "person.crop.circle")
                    }
                }
            }
        }
        .sheet(isPresented: $showAddFriend) {
            AddFriendView()
                .environmentObject(social)
        }
        .sheet(item: $authMode) { mode in
            AuthView(mode: mode)
                .environmentObject(social)
                .environmentObject(store)
        }
        .task { await social.start() }
        .alert("Vrienden", isPresented: Binding(
            get: { social.message != nil && social.isSignedIn },
            set: { if !$0 { social.message = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(social.message ?? "")
        }
    }
}

// MARK: - Zonder account

struct SocialWelcomeView: View {
    @EnvironmentObject private var social: SocialStore
    @Binding var authMode: AuthView.Mode?

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                    Text("Samen focussen")
                        .font(.title2.weight(.semibold))
                    FeatureRow(systemImage: "person.2", title: L("Vrienden toevoegen"),
                               text: L("Via je gebruikersnaam of een uitnodigingslink."))
                    FeatureRow(systemImage: "list.number", title: L("Ranglijst"),
                               text: L("Vergelijk je focustijd, XP of streak per week, maand of altijd."))
                    FeatureRow(systemImage: "hand.raised", title: L("Jij kiest wat je deelt"),
                               text: L("Alleen totalen die jij aanzet. Nooit welke apps je blokkeert, je schermtijd, taken of notities."))
                }
                .padding(.vertical, Theme.Spacing.s)
            } footer: {
                Text("Een account is optioneel. Zonder account werkt FocusBlok precies hetzelfde en blijft alles op deze telefoon.")
            }

            if let code = social.pendingInviteCode {
                Section {
                    Label("Je hebt een uitnodiging (\(code)). Maak een account of log in om hem te accepteren.",
                          systemImage: "envelope.open")
                }
            }

            if social.isDemo {
                Section {
                    Label("Demo: er is nog geen vriendenserver. Je account en vrienden bestaan alleen tot je de app sluit.",
                          systemImage: "info.circle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            // Eén hoofdactie in inkt; inloggen als gewone tweede actie (HIG Buttons › Style).
            Section {
                Button { authMode = .register } label: {
                    PrimaryButtonLabel(L("Account maken"))
                }
                .primaryButtonStyle()
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            Section {
                Button("Inloggen") { authMode = .login }
            }

            if let message = social.message {
                Section {
                    Text(message).font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .listStyle(.insetGrouped)
    }
}

// MARK: - Met account

private struct FriendsListView: View {
    @EnvironmentObject private var social: SocialStore
    @EnvironmentObject private var store: AppStore
    @Binding var showAddFriend: Bool
    @State private var action: UserAction?

    var body: some View {
        List {
            if social.isDemo {
                Section {
                    Label("Demo met voorbeeldvrienden. Er gaat niets over internet.", systemImage: "info.circle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Picker("Wat", selection: $social.metric) {
                    ForEach(LeaderboardMetric.shown) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                if social.metric.usesPeriod {
                    Picker("Periode", selection: $social.period) {
                        ForEach(LeaderboardPeriod.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: Theme.Spacing.s, trailing: 0))

            leaderboardSection

            if !social.requests.incoming.isEmpty || !social.requests.outgoing.isEmpty {
                Section {
                    NavigationLink { FriendRequestsView() } label: {
                        Label("Vriendschapsverzoeken", systemImage: "person.crop.circle.badge.questionmark")
                    }
                    .badge(social.incomingCount)
                }
            }

            Section {
                if social.friends.isEmpty {
                    Button { showAddFriend = true } label: {
                        Label("Voeg je eerste vriend toe", systemImage: "person.badge.plus")
                    }
                }
                ForEach(social.friends) { friend in
                    HStack(spacing: Theme.Spacing.m) {
                        AvatarView(name: friend.user.username, size: Theme.Size.avatarSmall)
                        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                            Text(friend.user.username)
                            Text("Vrienden sinds \(friend.since.appFormatted(date: .abbreviated, time: .omitted))")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .frame(minHeight: Theme.Size.minTapTarget)
                    .contextMenu { UserActionMenu(user: friend.user, isFriend: true, action: $action) }
                    .swipeActions {
                        Button(role: .destructive) { action = .remove(friend.user) } label: {
                            Label("Verwijder", systemImage: "person.badge.minus")
                        }
                        Button { action = .report(friend.user) } label: {
                            Label("Rapporteer", systemImage: "exclamationmark.bubble")
                        }
                    }
                }
            } header: {
                Text("Vrienden (\(social.friends.count))")
            } footer: {
                if !social.friends.isEmpty {
                    Text("Houd een vriend ingedrukt of veeg naar links om te verwijderen, blokkeren of rapporteren.")
                }
            }
        }
        .listStyle(.insetGrouped)
        .refreshable { await reloadAll() }
        .task { await reloadAll() }
        .onChange(of: social.metric) { _ in Task { await social.loadLeaderboard() } }
        .onChange(of: social.period) { _ in Task { await social.loadLeaderboard() } }
        .userActions($action)
    }

    @ViewBuilder
    private var leaderboardSection: some View {
        Section {
            if let board = social.leaderboard, board.metric == social.metric {
                if board.entries.isEmpty {
                    Text("Nog niemand op de ranglijst.").foregroundStyle(.secondary)
                }
                ForEach(board.entries) { entry in
                    RankRow(rank: entry.rank, name: entry.user.username, value: board.metric.format(entry.value),
                            isCurrentUser: entry.isMe)
                        .contextMenu {
                            if !entry.isMe {
                                UserActionMenu(user: entry.user, isFriend: true, action: $action)
                            }
                        }
                }
            } else if social.isLoading {
                HStack { Spacer(); ProgressView(); Spacer() }
            } else {
                Text("De ranglijst kon niet worden geladen. Trek omlaag om het opnieuw te proberen.")
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text(header)
        } footer: {
            if !social.sharing.shares(social.metric) {
                Text(notSharedText)
            } else if social.metric.usesPeriod && social.period == .week {
                Text("De week loopt van maandag tot en met zondag.")
            }
        }
    }

    private var notSharedText: String {
        switch social.metric {
        case .focusMinutes: return L("Je deelt je focustijd niet, dus je staat zelf niet in deze ranglijst. Aanpassen kan bij Account > Wat je deelt.")
        case .xp: return L("Je deelt je focus-XP niet, dus je staat zelf niet in deze ranglijst. Aanpassen kan bij Account > Wat je deelt.")
        case .streak: return L("Je deelt je streak niet, dus je staat zelf niet in deze ranglijst. Aanpassen kan bij Account > Wat je deelt.")
        }
    }

    private var header: String {
        switch social.metric {
        case .focusMinutes:
            switch social.period {
            case .week: return L("Focustijd · deze week", comment: "Kop van de ranglijst")
            case .month: return L("Focustijd · deze maand", comment: "Kop van de ranglijst")
            case .all: return L("Focustijd · altijd", comment: "Kop van de ranglijst")
            }
        case .xp: return L("Focus-XP")
        case .streak: return L("Streak")
        }
    }

    private func reloadAll() async {
        await social.syncStats(store.leaderboardStats)
        await social.reload()
    }
}

// MARK: - Acties op een gebruiker (verwijderen, blokkeren, rapporteren)

enum UserAction: Identifiable {
    case remove(PublicUser)
    case block(PublicUser)
    case report(PublicUser)

    var id: String {
        switch self {
        case let .remove(u): return "remove-\(u.id)"
        case let .block(u): return "block-\(u.id)"
        case let .report(u): return "report-\(u.id)"
        }
    }

    var user: PublicUser {
        switch self {
        case let .remove(u), let .block(u), let .report(u): return u
        }
    }
}

struct UserActionMenu: View {
    let user: PublicUser
    var isFriend: Bool
    @Binding var action: UserAction?

    var body: some View {
        if isFriend {
            Button(role: .destructive) { action = .remove(user) } label: {
                Label("Verwijder als vriend", systemImage: "person.badge.minus")
            }
        }
        Button(role: .destructive) { action = .block(user) } label: {
            Label("Blokkeer", systemImage: "hand.raised")
        }
        Button { action = .report(user) } label: {
            Label("Rapporteer", systemImage: "exclamationmark.bubble")
        }
    }
}

extension View {
    /// Bevestiging voor verwijderen/blokkeren en het rapportageformulier.
    func userActions(_ action: Binding<UserAction?>) -> some View {
        modifier(UserActionsModifier(action: action))
    }
}

private struct UserActionsModifier: ViewModifier {
    @EnvironmentObject private var social: SocialStore
    @Binding var action: UserAction?
    @State private var reportUser: PublicUser?

    private var confirming: Binding<Bool> {
        Binding(
            get: {
                switch action {
                case .remove, .block: return true
                default: return false
                }
            },
            set: { if !$0 { action = nil } }
        )
    }

    func body(content: Content) -> some View {
        content
            .confirmationDialog(title, isPresented: confirming, titleVisibility: .visible, presenting: action) { action in
                switch action {
                case let .remove(user):
                    Button("Verwijder \(user.username)", role: .destructive) { run { try await social.removeFriend(user) } }
                case let .block(user):
                    Button("Blokkeer \(user.username)", role: .destructive) { run { try await social.block(user) } }
                case .report:
                    EmptyView()
                }
            } message: { action in
                switch action {
                case .remove: Text("Jullie zien elkaar niet meer in de ranglijst. \(action.user.username) krijgt hier geen melding van.")
                case .block: Text("\(action.user.username) kan je niet meer vinden of een verzoek sturen, en jullie zijn geen vrienden meer. Opheffen kan bij Account > Geblokkeerd.")
                case .report: EmptyView()
                }
            }
            .onChange(of: action?.id) { _ in
                if case let .report(user) = action {
                    reportUser = user
                    action = nil
                }
            }
            .sheet(item: $reportUser) { user in
                ReportView(user: user)
                    .environmentObject(social)
            }
    }

    private var title: String {
        switch action {
        case .remove: return L("Vriend verwijderen?")
        case .block: return L("Gebruiker blokkeren?")
        default: return ""
        }
    }

    private func run(_ work: @escaping () async throws -> Void) {
        Task {
            do {
                try await work()
                Haptics.success()
            } catch {
                social.handle(error)
            }
        }
    }
}
