import SwiftUI

/// Vriend toevoegen op gebruikersnaam of met een code, of zelf een uitnodiging delen.
struct AddFriendView: View {
    @EnvironmentObject private var social: SocialStore
    @Environment(\.dismiss) private var dismiss

    @State private var username = ""
    @State private var code = ""
    @State private var invite: Invite?
    @State private var busy = false
    @State private var result: String?
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Gebruikersnaam", text: $username)
                        .keyboardType(.asciiCapable)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.send)
                        .onSubmit(sendRequest)
                        .limitText($username, to: SocialValidation.usernameRange.upperBound)
                    Button("Stuur verzoek", action: sendRequest)
                        .disabled(busy || SocialValidation.usernameProblem(username) != nil)
                } header: {
                    Text("Op gebruikersnaam")
                } footer: {
                    Text("Typ de volledige gebruikersnaam. Zoeken op een deel van een naam kan niet, zodat niemand zomaar namen kan verzamelen.")
                }

                Section {
                    TextField("Code, bijvoorbeeld K7Q2-M9XD", text: $code)
                        .font(.body.monospaced())
                        .keyboardType(.asciiCapable)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .onSubmit(redeem)
                        .limitText($code, to: 12)
                    Button("Gebruik code", action: redeem)
                        .disabled(busy || SocialValidation.normalizedInviteCode(code).count != 8)
                } header: {
                    Text("Met een uitnodigingscode")
                } footer: {
                    Text("Met een code van een vriend zijn jullie meteen vrienden.")
                }

                Section {
                    if let invite {
                        LabeledContent("Jouw code") {
                            Text(invite.code)
                                .font(.title3.monospaced().weight(.semibold))
                                .foregroundStyle(.primary)
                                .textSelection(.enabled)
                        }
                        LabeledContent("Geldig tot", value: invite.expiresAt.appFormatted(date: .abbreviated, time: .omitted))
                        ShareLink(item: L("Focus je met me mee in Outstudy? Open Outstudy > Vrienden > Vriend toevoegen en vul mijn code in: \(invite.code). Of tik op \(invite.appLink.absoluteString)")) {
                            Label("Deel uitnodiging", systemImage: "square.and.arrow.up")
                        }
                    } else {
                        Button { makeInvite() } label: {
                            Label("Maak een uitnodiging", systemImage: "link")
                        }
                        .disabled(busy)
                    }
                } header: {
                    Text("Nodig iemand uit")
                } footer: {
                    Text("Een code is 7 dagen geldig. Een nieuwe code maakt de vorige ongeldig. Deel hem alleen met mensen die je kent.")
                }

                if let error {
                    Section {
                        Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(Theme.Colors.critical)
                    }
                }
                if let result {
                    Section {
                        Label(result, systemImage: "checkmark.circle").foregroundStyle(Theme.Colors.positive)
                    }
                }
            }
            .navigationTitle(L("Vriend toevoegen"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Klaar") { dismiss() }
                    .confirmationTint()
                }
            }
            .overlay { if busy { ProgressView() } }
        }
    }

    private func formatted(_ code: String) -> String {
        code.count == 8 ? "\(code.prefix(4))-\(code.suffix(4))" : code
    }

    private func run(_ work: @escaping () async throws -> String) {
        busy = true
        error = nil
        result = nil
        Task {
            defer { busy = false }
            do {
                result = try await work()
                Haptics.success()
            } catch {
                Haptics.warning()
                self.error = error.localizedDescription
            }
        }
    }

    private func sendRequest() {
        guard SocialValidation.usernameProblem(username) == nil else { return }
        let name = SocialValidation.normalizedUsername(username)
        run {
            let friendsNow = try await social.sendRequest(to: name)
            username = ""
            return friendsNow ? L("\(name) had jou al een verzoek gestuurd. Jullie zijn nu vrienden.") : L("Verzoek verstuurd naar \(name).")
        }
    }

    private func redeem() {
        let clean = SocialValidation.normalizedInviteCode(code)
        guard clean.count == 8 else { return }
        run {
            try await social.redeemInvite(clean)
            code = ""
            return L("Gelukt, jullie zijn nu vrienden.")
        }
    }

    private func makeInvite() {
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do {
                invite = try await social.createInvite()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

/// Binnengekomen en verstuurde vriendschapsverzoeken.
struct FriendRequestsView: View {
    @EnvironmentObject private var social: SocialStore
    @State private var action: UserAction?

    var body: some View {
        List {
            Section("Ontvangen") {
                if social.requests.incoming.isEmpty {
                    Text("Geen nieuwe verzoeken.").foregroundStyle(.secondary)
                }
                ForEach(social.requests.incoming) { request in
                    HStack(spacing: Theme.Spacing.m) {
                        AvatarView(name: request.from.username, size: Theme.Size.avatarSmall)
                        Text(request.from.username).lineLimit(1)
                        Spacer()
                        Button { run { try await social.decline(request) } } label: {
                            Image(systemName: "xmark")
                                .foregroundStyle(.secondary)
                                .frame(width: Theme.Size.minTapTarget, height: Theme.Size.minTapTarget)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Weiger verzoek van \(request.from.username)")
                        Button { run { try await social.accept(request) } } label: {
                            Image(systemName: "checkmark")
                                .fontWeight(.semibold)
                                .frame(width: Theme.Size.minTapTarget, height: Theme.Size.minTapTarget)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Accepteer verzoek van \(request.from.username)")
                    }
                    .contextMenu { UserActionMenu(user: request.from, isFriend: false, action: $action) }
                }
            }

            Section {
                if social.requests.outgoing.isEmpty {
                    Text("Geen openstaande verzoeken.").foregroundStyle(.secondary)
                }
                ForEach(social.requests.outgoing) { request in
                    HStack(spacing: Theme.Spacing.m) {
                        AvatarView(name: request.to.username, size: Theme.Size.avatarSmall)
                        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                            Text(request.to.username)
                            Text("Verstuurd \(request.createdAt.appFormatted(date: .abbreviated, time: .omitted))")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .swipeActions {
                        Button(role: .destructive) { run { try await social.cancel(request) } } label: {
                            Label("Intrekken", systemImage: "xmark")
                        }
                    }
                }
            } header: {
                Text("Verstuurd")
            } footer: {
                if !social.requests.outgoing.isEmpty {
                    Text("Veeg naar links om een verzoek in te trekken.")
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(L("Verzoeken"))
        .refreshable { await social.reload() }
        .userActions($action)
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

/// Een gebruiker rapporteren. Je kunt hem meteen ook blokkeren.
struct ReportView: View {
    @EnvironmentObject private var social: SocialStore
    @Environment(\.dismiss) private var dismiss
    let user: PublicUser
    /// Voor het melden van een groepsnaam: reden en toelichting staan alvast ingevuld.
    var presetReason: ReportReason?
    var presetDetails: String?

    @State private var reason: ReportReason = .username
    @State private var details = ""
    @State private var alsoBlock = true
    @State private var busy = false
    @State private var error: String?
    @State private var done = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Reden", selection: $reason) {
                        ForEach(ReportReason.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: {
                    Text("Wat is er aan de hand met \(user.username)?")
                }

                Section {
                    TextField("Toelichting (optioneel)", text: $details, axis: .vertical)
                        .lineLimit(3...6)
                        .limitText($details, to: SocialValidation.reportDetailsMax)
                } footer: {
                    Text("Wij bekijken elke melding binnen 24 uur. \(user.username) ziet niet dat jij dit gemeld hebt.")
                }

                Section {
                    Toggle("Blokkeer \(user.username) ook", isOn: $alsoBlock)
                }

                if let error {
                    Section {
                        Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(Theme.Colors.critical)
                    }
                }
            }
            .navigationTitle(L("Rapporteer"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuleer") { dismiss() }.disabled(busy)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Verstuur", action: send).disabled(busy)
                    .confirmationTint()
                }
            }
            .onAppear {
                if let presetReason { reason = presetReason }
                if let presetDetails, details.isEmpty { details = presetDetails }
                // Een groepsnaam melden: niet standaard ook de beheerder blokkeren.
                if presetReason != nil { alsoBlock = false }
            }
            .alert("Bedankt voor je melding", isPresented: $done) {
                Button("OK") { dismiss() }
            } message: {
                Text(alsoBlock ? "We kijken ernaar. \(user.username) is geblokkeerd." : "We kijken ernaar.")
            }
        }
    }

    private func send() {
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do {
                try await social.report(user, reason: reason, details: details)
                if alsoBlock { try await social.block(user) }
                Haptics.success()
                done = true
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
