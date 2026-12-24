import SwiftUI

// Tab Samen (strategie sectie 7 en 9, fase 5): studeren voelt minder eenzaam.
// Bovenaan wie van je groepjes nu studeert, dan per groepje het groepsdoel van de week, daarna je vrienden.
// Sociale steun in plaats van rangorde: geen plaatsnummers in groepjes. De ranglijst met vrienden blijft bereikbaar
// onder Vrienden. Gedeeld wordt alleen wat de server in docs/supabase-contract.md › Samen noemt.

/// Tabblad Samen. Host voor de tabbalk (de navigatie bepaalt waar het staat).
struct SamenTab: View {
    var body: some View {
        NavigationStack { SamenView() }
    }
}

struct SamenView: View {
    @EnvironmentObject private var social: SocialStore
    @EnvironmentObject private var store: AppStore
    @State private var authMode: AuthView.Mode?
    @State private var showCreate = false
    @State private var showAddFriend = false
    @State private var answering: GroupInvite?

    var body: some View {
        Group {
            if social.isSignedIn {
                content
            } else {
                SocialWelcomeView(authMode: $authMode)
            }
        }
        .navigationTitle(L("Samen"))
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
        .sheet(isPresented: $showCreate) {
            CreateGroupView().environmentObject(social)
        }
        .sheet(isPresented: $showAddFriend) {
            AddFriendView().environmentObject(social)
        }
        .sheet(item: $answering) { invite in
            AcceptGroupInviteView(invite: invite)
                .environmentObject(social)
                .environmentObject(store)
        }
        .sheet(item: $authMode) { mode in
            AuthView(mode: mode)
                .environmentObject(social)
                .environmentObject(store)
        }
        .task { await social.start() }
        .alert(L("Samen"), isPresented: Binding(
            get: { social.message != nil && social.isSignedIn },
            set: { if !$0 { social.message = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(social.message ?? "")
        }
    }

    private var content: some View {
        List {
            if social.isDemo {
                Section {
                    Label("Demo met voorbeeldvrienden. Er gaat niets over internet.", systemImage: "info.circle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            let studying = social.samen.studyingNow
            if !studying.isEmpty {
                Section {
                    ForEach(studying) { member in
                        StudyingRow(member: member)
                    }
                } header: {
                    Text("Nu aan het studeren")
                }
            }

            if !social.samen.invites.isEmpty {
                Section {
                    ForEach(social.samen.invites) { invite in
                        Button { answering = invite } label: {
                            GroupInviteRow(invite: invite)
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text("Uitnodigingen")
                }
            }

            if social.samen.groups.isEmpty {
                Section {
                    EmptyGroupsCard { showCreate = true }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            } else {
                ForEach(social.samen.groups) { group in
                    Section {
                        NavigationLink { GroupDetailView(groupID: group.id) } label: {
                            GroupGoalRow(group: group)
                        }
                        ForEach(group.activeMembers) { member in
                            MemberRow(member: member)
                        }
                    } header: {
                        Text(group.name)
                    } footer: {
                        if group.me?.weekMinutes == nil {
                            Text("Je deelt je focustijd niet, dus jouw minuten tellen nog niet mee. Aanpassen kan bij Account > Wat je deelt.")
                        } else if group.hiddenMembers > 0 {
                            Text("Verborgen: \(group.hiddenMembers), omdat een van jullie de ander blokkeerde.")
                        }
                    }
                }
                if social.samen.groups.count < 3 {
                    Section {
                        Button { showCreate = true } label: {
                            Label("Nieuw groepje", systemImage: "plus.circle")
                        }
                    }
                }
            }

            Section {
                NavigationLink { FriendsView() } label: {
                    Label("Vrienden en ranglijst", systemImage: "person.2")
                }
                .badge(social.incomingCount)
            } footer: {
                Text("Je groepje ziet alleen je gebruikersnaam, je focusminuten van deze week en, als je dat aanzet, tot wanneer je blok loopt. Nooit je apps, schermtijd, taken of gezondheidsgegevens.")
            }
        }
        .listStyle(.insetGrouped)
        .refreshable { await reload() }
        .task { await reload() }
    }

    private func reload() async {
        await social.syncStats(store.leaderboardStats)
        await social.reload()
    }
}

// MARK: - Rijen

/// Groepsdoel van de week: een ring en "12 u van 40 uur".
struct GroupGoalRow: View {
    let group: StudyGroup
    @ScaledMetric(relativeTo: .title2) private var ringSize: CGFloat = 52

    var body: some View {
        HStack(spacing: Theme.Spacing.l) {
            ZStack {
                Circle().stroke(Theme.Colors.fill, lineWidth: 6)
                Circle()
                    .trim(from: 0, to: group.progress)
                    .stroke(.tint, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text(group.progress, format: .percent.precision(.fractionLength(0)))
                    .font(.caption.weight(.semibold).monospacedDigit())
            }
            .frame(width: ringSize, height: ringSize)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text("Samen deze week").font(.subheadline).foregroundStyle(.secondary)
                Text(SamenFormat.minutes(group.weekMinutes))
                    .font(Theme.Typography.metric.monospacedDigit())
                Text("van \(SamenFormat.goal(group.weeklyGoalMinutes))")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, Theme.Spacing.xs)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L("Samen deze week \(SamenFormat.minutes(group.weekMinutes)) van \(SamenFormat.goal(group.weeklyGoalMinutes))"))
    }
}

struct MemberRow: View {
    let member: GroupMember

    var body: some View {
        HStack(spacing: Theme.Spacing.m) {
            AvatarView(name: member.user.username, size: Theme.Size.avatarSmall, highlighted: member.isStudying)
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(member.isMe ? L("\(member.user.username) (jij)") : member.user.username)
                if member.isStudying, let until = member.studyingUntil {
                    Label {
                        Text("Studeert tot \(until.appFormatted(date: .omitted, time: .shortened))")
                    } icon: {
                        Image(systemName: "book.closed.fill")
                    }
                    .font(.footnote).foregroundStyle(.secondary)
                } else if member.role == .owner {
                    Text("Beheerder").font(.footnote).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: Theme.Spacing.s)
            if let minutes = member.weekMinutes {
                Text(SamenFormat.minutes(minutes))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            } else {
                Text("deelt geen focustijd")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: Theme.Size.minTapTarget)
        .accessibilityElement(children: .combine)
    }
}

struct StudyingRow: View {
    let member: GroupMember

    var body: some View {
        HStack(spacing: Theme.Spacing.m) {
            AvatarView(name: member.user.username, size: Theme.Size.avatarSmall, highlighted: true)
            Text(member.user.username)
            Spacer(minLength: Theme.Spacing.s)
            if let until = member.studyingUntil {
                // Telt vanzelf af, zonder te verversen.
                Text(timerInterval: Date()...max(until, Date()), countsDown: true)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: Theme.Size.minTapTarget)
        .accessibilityElement(children: .combine)
    }
}

struct GroupInviteRow: View {
    let invite: GroupInvite

    var body: some View {
        HStack(spacing: Theme.Spacing.m) {
            Image(systemName: "person.3")
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: Theme.Size.avatarSmall)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(invite.group.name).font(.body.weight(.semibold))
                if let by = invite.invitedBy {
                    Text("Van \(by.username) · doel \(SamenFormat.goal(invite.group.weeklyGoalMinutes))")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .frame(minHeight: Theme.Size.minTapTarget)
        .contentShape(Rectangle())
    }
}

/// Lege staat: uitleg in drie regels en één hoofdactie.
struct EmptyGroupsCard: View {
    var create: () -> Void

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                Text("Studeer samen").font(.title2.weight(.semibold))
                FeatureRow(systemImage: "person.3", title: L("Een groepje van max. 4"),
                           text: L("Nodig vrienden uit met wie je echt studeert."))
                FeatureRow(systemImage: "circle.dashed", title: L("Eén doel per week"),
                           text: L("Bijvoorbeeld samen 40 uur. Iedere minuut telt mee, niemand staat onderaan."))
                FeatureRow(systemImage: "book.closed", title: L("Zie wie er nu studeert"),
                           text: L("Alleen als je dat zelf aanzet."))
                Button(action: create) {
                    PrimaryButtonLabel(L("Groepje maken"))
                }
                .primaryButtonStyle()
            }
        }
    }
}

// MARK: - Groepje

struct GroupDetailView: View {
    @EnvironmentObject private var social: SocialStore
    @Environment(\.dismiss) private var dismiss
    let groupID: UUID
    @State private var showInvite = false
    @State private var showEdit = false
    @State private var confirmLeave = false
    @State private var removing: GroupMember?
    @State private var action: UserAction?
    @State private var reportGroupName = false

    private var group: StudyGroup? { social.samen.groups.first { $0.id == groupID } }

    var body: some View {
        Group {
            if let group {
                list(group)
            } else {
                ContentUnavailableLabel()
            }
        }
        .navigationTitle(group?.name ?? L("Groepje"))
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func list(_ group: StudyGroup) -> some View {
        List {
            Section {
                GroupGoalRow(group: group)
            }

            Section {
                ForEach(group.activeMembers) { member in
                    MemberRow(member: member)
                        .contextMenu { memberMenu(member, in: group) }
                        .swipeActions {
                            if group.isOwner && !member.isMe {
                                Button(role: .destructive) { removing = member } label: {
                                    Label("Verwijder", systemImage: "person.badge.minus")
                                }
                            }
                        }
                }
                ForEach(group.invited) { member in
                    HStack(spacing: Theme.Spacing.m) {
                        AvatarView(name: member.user.username, size: Theme.Size.avatarSmall)
                        Text(member.user.username).foregroundStyle(.secondary)
                        Spacer()
                        Text("Uitgenodigd").font(.footnote).foregroundStyle(.secondary)
                    }
                    .frame(minHeight: Theme.Size.minTapTarget)
                    .swipeActions {
                        Button(role: .destructive) { run { try await social.remove(member, from: group) } } label: {
                            Label("Intrekken", systemImage: "xmark")
                        }
                    }
                }
                if group.openSeats > 0 {
                    Button { showInvite = true } label: {
                        Label("Vriend uitnodigen", systemImage: "person.badge.plus")
                    }
                }
            } header: {
                Text("Leden")
            } footer: {
                Text("\(group.openSeats) van 4 plekken vrij.")
            }

            Section {
                Toggle(isOn: Binding(
                    get: { group.sharesLive },
                    set: { on in run { try await social.setLive(on, in: group) } }
                )) {
                    Text("Laat zien wanneer ik studeer")
                }
            } footer: {
                Text("Je groepje ziet dan tijdens een blok tot hoe laat je studeert. Niet wat je studeert of welke apps op slot zijn.")
            }

            Section {
                if group.isOwner {
                    Button { showEdit = true } label: {
                        Label("Naam en doel aanpassen", systemImage: "pencil")
                    }
                } else {
                    Button { reportGroupName = true } label: {
                        Label("Groepsnaam rapporteren", systemImage: "exclamationmark.bubble")
                    }
                }
                Button(role: .destructive) { confirmLeave = true } label: {
                    Label("Groepje verlaten", systemImage: "rectangle.portrait.and.arrow.right")
                }
            }
        }
        .listStyle(.insetGrouped)
        .refreshable { await social.loadSamen() }
        .sheet(isPresented: $showInvite) {
            InviteToGroupView(groupID: group.id).environmentObject(social)
        }
        .sheet(isPresented: $showEdit) {
            CreateGroupView(editing: group).environmentObject(social)
        }
        .confirmationDialog(L("Groepje verlaten?"), isPresented: $confirmLeave, titleVisibility: .visible) {
            Button("Verlaat \(group.name)", role: .destructive) {
                run {
                    try await social.leave(group)
                    dismiss()
                }
            }
        } message: {
            Text("Je minuten tellen niet meer mee. Ben jij de beheerder, dan neemt het langst zittende lid het over.")
        }
        .confirmationDialog(L("Uit het groepje halen?"), isPresented: Binding(
            get: { removing != nil }, set: { if !$0 { removing = nil } }
        ), titleVisibility: .visible, presenting: removing) { member in
            Button("Verwijder \(member.user.username)", role: .destructive) {
                run { try await social.remove(member, from: group) }
            }
        }
        .sheet(isPresented: $reportGroupName) {
            if let owner = group.members.first(where: { $0.role == .owner }) {
                ReportView(user: owner.user, presetReason: .other,
                           presetDetails: L("Groepsnaam: \(group.name)"))
                    .environmentObject(social)
            }
        }
        .userActions($action)
    }

    @ViewBuilder
    private func memberMenu(_ member: GroupMember, in group: StudyGroup) -> some View {
        if !member.isMe {
            if group.isOwner {
                Button(role: .destructive) { removing = member } label: {
                    Label("Uit groepje halen", systemImage: "person.badge.minus")
                }
            }
            UserActionMenu(user: member.user, isFriend: false, action: $action)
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

/// Groepje bestaat niet meer (net verlaten, of een ander apparaat).
private struct ContentUnavailableLabel: View {
    var body: some View {
        VStack(spacing: Theme.Spacing.s) {
            Image(systemName: "person.3").font(.largeTitle).foregroundStyle(.secondary)
            Text("Dit groepje bestaat niet meer.").foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Maken en aanpassen

struct CreateGroupView: View {
    @EnvironmentObject private var social: SocialStore
    @Environment(\.dismiss) private var dismiss
    var editing: StudyGroup?

    @State private var name = ""
    @State private var hours = StudyGroup.defaultGoalMinutes / 60
    @State private var shareLive = true
    @State private var busy = false
    @State private var error: String?
    @FocusState private var nameFocused: Bool

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(L("Bijvoorbeeld Bieb-crew"), text: $name)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.done)
                        .focused($nameFocused)
                        .onChange(of: name) { value in
                            if value.count > StudyGroup.nameMax { name = String(value.prefix(StudyGroup.nameMax)) }
                        }
                } header: {
                    Text("Naam")
                } footer: {
                    Text("Iedereen in het groepje ziet deze naam.")
                }

                Section {
                    Stepper(value: $hours, in: 5...112, step: 5) {
                        Text("Samen \(hours) uur per week")
                    }
                } header: {
                    Text("Groepsdoel")
                } footer: {
                    Text("Met 4 personen is 40 uur ongeveer 10 uur per persoon. De week loopt van maandag tot en met zondag.")
                }

                if editing == nil {
                    Section {
                        Toggle("Laat zien wanneer ik studeer", isOn: $shareLive)
                    } footer: {
                        Text("Je groepje ziet dan tijdens een blok tot hoe laat je studeert. Niet wat je studeert of welke apps op slot zijn.")
                    }
                }

                if let error {
                    Section { Text(error).foregroundStyle(Theme.Colors.critical) }
                }
            }
            .navigationTitle(editing == nil ? L("Nieuw groepje") : L("Groepje aanpassen"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuleer") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(editing == nil ? L("Maak") : L("Bewaar")) { save() }
                        .disabled(trimmed.isEmpty || busy)
                }
            }
            .onAppear {
                if let editing {
                    name = editing.name
                    hours = max(5, editing.weeklyGoalMinutes / 60)
                } else {
                    nameFocused = true
                }
            }
        }
        .presentationDetents([.large])
    }

    private func save() {
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do {
                if let editing {
                    try await social.updateGroup(editing, name: trimmed == editing.name ? nil : trimmed,
                                                 goalMinutes: hours * 60)
                } else {
                    try await social.createGroup(name: trimmed, goalMinutes: hours * 60, shareLive: shareLive)
                }
                Haptics.success()
                dismiss()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

// MARK: - Uitnodigen

struct InviteToGroupView: View {
    @EnvironmentObject private var social: SocialStore
    @Environment(\.dismiss) private var dismiss
    let groupID: UUID
    @State private var showAddFriend = false
    @State private var invited: Set<UUID> = []
    @State private var error: String?

    private var group: StudyGroup? { social.samen.groups.first { $0.id == groupID } }

    var body: some View {
        NavigationStack {
            List {
                if let group {
                    let friends = social.invitableFriends(for: group)
                    Section {
                        if friends.isEmpty {
                            Text("Al je vrienden zitten al in dit groepje, of je hebt nog geen vrienden.")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(friends) { friend in
                            HStack(spacing: Theme.Spacing.m) {
                                AvatarView(name: friend.user.username, size: Theme.Size.avatarSmall)
                                Text(friend.user.username)
                                Spacer()
                                if invited.contains(friend.id) {
                                    Text("Uitgenodigd").font(.footnote).foregroundStyle(.secondary)
                                } else {
                                    Button(L("Nodig uit")) { invite(friend.user, to: group) }
                                        .buttonStyle(.bordered)
                                        .disabled(group.openSeats == 0)
                                }
                            }
                            .frame(minHeight: Theme.Size.minTapTarget)
                        }
                    } footer: {
                        Text("Je vriend moet de uitnodiging zelf accepteren. \(group.openSeats) van 4 plekken vrij.")
                    }
                }
                Section {
                    Button { showAddFriend = true } label: {
                        Label("Nieuwe vriend toevoegen", systemImage: "person.badge.plus")
                    }
                } footer: {
                    Text("Nog niet bevriend? Stuur je uitnodigingslink. Daarna kun je ze hier uitnodigen.")
                }
                if let error {
                    Section { Text(error).foregroundStyle(Theme.Colors.critical) }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(L("Vriend uitnodigen"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Klaar") { dismiss() }
                }
            }
            .sheet(isPresented: $showAddFriend) {
                AddFriendView().environmentObject(social)
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func invite(_ user: PublicUser, to group: StudyGroup) {
        error = nil
        Task {
            do {
                try await social.invite(user, to: group)
                invited.insert(user.id)
                Haptics.success()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

// MARK: - Uitnodiging beantwoorden

/// Accepteren met uitleg wat je deelt. Toestemming per onderdeel, vooraf (privacy by design).
struct AcceptGroupInviteView: View {
    @EnvironmentObject private var social: SocialStore
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let invite: GroupInvite
    @State private var shareLive = true
    @State private var shareMinutes = true
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text(invite.group.name).font(.title3.weight(.semibold))
                        if let by = invite.invitedBy {
                            Text("\(by.username) nodigt je uit om samen te studeren.")
                                .foregroundStyle(.secondary)
                        }
                        Text("Doel: samen \(SamenFormat.goal(invite.group.weeklyGoalMinutes)) per week · \(invite.group.memberCount) van 4 leden")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, Theme.Spacing.xs)
                }

                Section {
                    if !social.sharing.focusMinutes {
                        Toggle("Deel mijn focusminuten", isOn: $shareMinutes)
                    }
                    Toggle("Laat zien wanneer ik studeer", isOn: $shareLive)
                } header: {
                    Text("Wat je groepje ziet")
                } footer: {
                    Text("Altijd je gebruikersnaam. Focusminuten tellen mee voor het groepsdoel; zonder delen staat er \"deelt geen focustijd\". Nooit je apps, schermtijd, taken of gezondheidsgegevens. Aanpassen of weggaan kan altijd.")
                }

                if let error {
                    Section { Text(error).foregroundStyle(Theme.Colors.critical) }
                }

                Section {
                    Button { respond(true) } label: {
                        PrimaryButtonLabel(L("Doe mee"))
                    }
                    .primaryButtonStyle()
                    .disabled(busy)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                Section {
                    Button("Sla over", role: .destructive) { respond(false) }
                        .disabled(busy)
                }
            }
            .navigationTitle(L("Uitnodiging"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Later") { dismiss() }
                }
            }
        }
    }

    private func respond(_ accept: Bool) {
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do {
                try await social.respond(to: invite, accept: accept, shareLive: shareLive,
                                         shareMinutes: shareMinutes, stats: store.leaderboardStats)
                if accept { Haptics.success() }
                dismiss()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

// MARK: - Uitnodigen op het juiste moment

/// Kaart die na het derde afgeronde blok (en aan het eind van een seizoen) voorstelt een vriend uit te nodigen.
/// Gebruikt de bestaande uitnodigingslink (AddFriendView). Elk moment wordt hooguit één keer getoond.
struct SamenInviteCard: View {
    @EnvironmentObject private var social: SocialStore
    @EnvironmentObject private var store: AppStore
    let moment: SamenInviteMoment
    @State private var showAddFriend = false
    @State private var dismissed = false

    var body: some View {
        if social.isEnabled && !dismissed {
            Card {
                HStack(alignment: .top, spacing: Theme.Spacing.m) {
                    Image(systemName: "person.2")
                        .font(.title2)
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text(title).font(.headline)
                        Text(text).font(.subheadline).foregroundStyle(.secondary)
                        Button(L("Nodig een vriend uit")) { showAddFriend = true }
                            .font(.subheadline.weight(.semibold))
                            .padding(.top, Theme.Spacing.xs)
                    }
                    Spacer(minLength: 0)
                    Button {
                        dismissed = true
                    } label: {
                        Image(systemName: "xmark")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: Theme.Size.minTapTarget, height: Theme.Size.minTapTarget)
                    }
                    .accessibilityLabel(L("Sluit"))
                    .padding(-Theme.Spacing.m)
                }
            }
            .onAppear { moment.markShown() }
            .sheet(isPresented: $showAddFriend) {
                Group {
                    if social.isSignedIn {
                        AddFriendView()
                    } else {
                        NavigationStack { SamenView() }
                    }
                }
                .environmentObject(social)
                .environmentObject(store)
            }
        }
    }

    private var title: String {
        switch moment {
        case .thirdBlock: return L("Al 3 blokken. Samen gaat het makkelijker")
        case .seasonEnd: return L("Volgend seizoen samen?")
        }
    }

    private var text: String {
        switch moment {
        case .thirdBlock: return L("Studeer met een vriend in een groepje en werk aan één doel per week.")
        case .seasonEnd: return L("Begin het nieuwe seizoen met een groepje en een gezamenlijk weekdoel.")
        }
    }
}
