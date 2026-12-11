import SwiftUI

/// Account maken of inloggen. Na het maken van een account kies je meteen wat je deelt (standaard niets).
struct AuthView: View {
    enum Mode: String, Identifiable {
        case register, login
        var id: String { rawValue }
    }

    @EnvironmentObject private var social: SocialStore
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State var mode: Mode
    @State private var password = ""
    @State private var username = ""
    @State private var isAtLeast16 = false
    @State private var acceptedTerms = false
    @State private var busy = false
    @State private var error: String?
    @State private var info: String?
    @State private var choosingSharing = false
    /// Apple- of Google-account zonder Outstudy-account: eerst een gebruikersnaam kiezen.
    @State private var pendingSocial: SocialCredential?

    private enum Field { case username, password }
    @FocusState private var focus: Field?

    private var problems: [String] {
        var list: [String] = []
        switch mode {
        case .register:
            if let p = SocialValidation.newUsernameProblem(username) { list.append(p) }
            if let p = SocialValidation.passwordProblem(password, username: username) { list.append(p) }
        case .login:
            if username.trimmingCharacters(in: .whitespaces).isEmpty { list.append(L("Vul je gebruikersnaam in.")) }
            if password.isEmpty { list.append(L("Vul je wachtwoord in.")) }
        }
        return list
    }

    private var canSubmit: Bool {
        problems.isEmpty && !busy && (mode == .login || (isAtLeast16 && acceptedTerms))
    }

    var body: some View {
        NavigationStack {
            if choosingSharing {
                SharingSettingsView(isOnboarding: true) { dismiss() }
            } else if let credential = pendingSocial {
                SocialSignupView(credential: credential, onCreated: { choosingSharing = true }, onCancel: { pendingSocial = nil })
            } else {
                form
            }
        }
        .interactiveDismissDisabled(busy)
        .monochromeToggles()
    }

    private var form: some View {
        Form {
            if SocialConfig.offersSocialLogin {
                Section {
                    SocialLoginButtons(disabled: busy) { handleSocial($0) }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: Theme.Spacing.xs, leading: 0, bottom: Theme.Spacing.xs, trailing: 0))
                } footer: {
                    Text("Met Apple of Google log je in zonder wachtwoord. Outstudy krijgt je naam of e-mailadres niet te zien en bewaart ze niet. Liever niet? Gebruik hieronder een gebruikersnaam en wachtwoord.")
                }
            }

            if mode == .register {
                Section {
                    TextField("Gebruikersnaam", text: $username)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .username)
                        .submitLabel(.next)
                        .onSubmit { focus = .password }
                        .limitText($username, to: SocialValidation.usernameRange.upperBound)
                    SecureField("Wachtwoord", text: $password)
                        .textContentType(.newPassword)
                        .focused($focus, equals: .password)
                        .submitLabel(.done)
                } footer: {
                    Text("Je gebruikersnaam is het enige wat vrienden van je zien; gebruik liever niet je volledige naam. Wachtwoord: minstens 12 tekens, bijvoorbeeld een korte zin. Er is geen e-mailadres, dus een vergeten wachtwoord kan niet worden hersteld. Laat iCloud-sleutelhanger het bewaren.")
                }

                Section {
                    Toggle("Ik ben 16 jaar of ouder", isOn: $isAtLeast16)
                    Toggle("Ik ga akkoord met de voorwaarden en de privacyverklaring", isOn: $acceptedTerms)
                    Link(destination: AppLinks.terms) { Label("Voorwaarden", systemImage: "doc.text") }
                    Link(destination: AppLinks.privacyPolicy) { Label("Privacyverklaring", systemImage: "hand.raised") }
                } footer: {
                    Text("Jonger dan 16? Gebruik Outstudy dan gewoon zonder account; alles behalve Vrienden werkt hetzelfde. Welke apps je blokkeert, je schermtijd, taken en je parkeerlijst gaan nooit naar de server. Je account verwijder je altijd zelf in de app.")
                }
            } else {
                Section {
                    TextField("Gebruikersnaam", text: $username)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .username)
                        .submitLabel(.next)
                        .onSubmit { focus = .password }
                    SecureField("Wachtwoord", text: $password)
                        .textContentType(.password)
                        .focused($focus, equals: .password)
                        .submitLabel(.go)
                        .onSubmit { if canSubmit { submit() } }
                } footer: {
                    Text("Wachtwoord vergeten? Dat kan nog niet worden hersteld, omdat Outstudy geen e-mailadres van je heeft. Je studiegegevens op deze telefoon blijven gewoon staan.")
                }
            }

            if let error {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(Theme.Colors.critical)
                }
            } else if !password.isEmpty, let first = problems.first {
                Section {
                    Text(first).font(.footnote).foregroundStyle(.secondary)
                }
            }

            // Hoofdactie: één massieve inktknop (HIG Buttons › Style), los van de rijen.
            Section {
                Button(action: submit) {
                    Group {
                        if busy {
                            ProgressView().tint(Theme.Colors.onAccent)
                        } else {
                            Text(mode == .register ? "Account maken" : "Inloggen")
                        }
                    }
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: Theme.Size.primaryButtonHeight - 14)
                }
                .primaryButtonStyle()
                .disabled(!canSubmit)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            Section {
                Button(mode == .register ? "Ik heb al een account" : "Nog geen account? Maak er een") {
                    mode = mode == .register ? .login : .register
                    error = nil
                }
            }
        }
        .navigationTitle(mode == .register ? L("Account maken") : L("Inloggen"))
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annuleer") { dismiss() }.disabled(busy)
            }
        }
        .alert(info ?? "", isPresented: Binding(get: { info != nil }, set: { if !$0 { info = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .onAppear { focus = .username }
    }

    private func handleSocial(_ result: Result<SocialCredential, SocialLoginError>) {
        switch result {
        case let .failure(failure):
            if failure != .cancelled {
                Haptics.warning()
                error = failure.localizedDescription
            }
        case let .success(credential):
            busy = true
            error = nil
            Task {
                defer { busy = false }
                do {
                    try await social.socialLogin(credential)
                    Haptics.success()
                    await social.syncStats(store.leaderboardStats, force: true)
                    dismiss()
                } catch SocialError.signupRequired {
                    // Nieuw bij Outstudy: eerst een gebruikersnaam kiezen en de voorwaarden accepteren.
                    pendingSocial = credential
                } catch {
                    Haptics.warning()
                    self.error = error.localizedDescription
                }
            }
        }
    }

    private func submit() {
        guard canSubmit else { return }
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do {
                switch mode {
                case .register:
                    try await social.register(username: username, password: password, isAtLeast16: isAtLeast16)
                    password = ""
                    Haptics.success()
                    choosingSharing = true
                case .login:
                    try await social.login(username: username, password: password)
                    password = ""
                    Haptics.success()
                    await social.syncStats(store.leaderboardStats, force: true)
                    dismiss()
                }
            } catch {
                Haptics.warning()
                self.error = error.localizedDescription
            }
        }
    }
}

/// Kies welke totalen je met vrienden deelt. Wat je uitzet, wordt van de server gewist.
struct SharingSettingsView: View {
    @EnvironmentObject private var social: SocialStore
    @EnvironmentObject private var store: AppStore
    var isOnboarding = false
    var onDone: (() -> Void)?

    @State private var sharing = SharingSettings()
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $sharing.focusMinutes) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                        Text("Focustijd")
                        Text("Minuten per dag van afgeronde blokken, en je totaal").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Toggle(isOn: $sharing.xp) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                        Text("Focus-XP")
                        Text("1 punt per gefocuste minuut van afgeronde blokken").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Toggle(isOn: $sharing.streak) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                        Text("Streak")
                        Text("Hoeveel dagen op rij je studeert").font(.footnote).foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Delen met vrienden")
            } footer: {
                Text("Alleen je vrienden zien wat je aanzet. Zet je iets uit, dan wordt het van de server gewist.")
            }

            Section("Nooit gedeeld") {
                Label("Welke apps en websites je blokkeert", systemImage: "lock")
                Label("Je schermtijd en hoe vaak je een app probeerde te openen", systemImage: "hourglass")
                Label("Je level en je XP-bonus (die hangen af van Schermtijd-gegevens)", systemImage: "star")
                Label("Taken, vakken en je parkeerlijst", systemImage: "note.text")
                Label("Wanneer je precies studeert", systemImage: "clock")
            }
            .foregroundStyle(.secondary)

            if let error {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(Theme.Colors.critical)
                }
            }

            Section {
                Button {
                    save()
                } label: {
                    Group {
                        if busy {
                            ProgressView().tint(Theme.Colors.onAccent)
                        } else {
                            Text(isOnboarding ? "Klaar" : "Bewaar")
                        }
                    }
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: Theme.Size.primaryButtonHeight - 14)
                }
                .primaryButtonStyle()
                .disabled(busy || (!isOnboarding && sharing == social.sharing))
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
        }
        .navigationTitle(L("Wat je deelt"))
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(isOnboarding)
        .onAppear { sharing = social.sharing }
    }

    private func save() {
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do {
                try await social.updateSharing(sharing, stats: store.leaderboardStats)
                Haptics.success()
                onDone?()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
