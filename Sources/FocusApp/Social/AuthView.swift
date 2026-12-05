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
    @State private var identifier = ""
    @State private var email = ""
    @State private var password = ""
    @State private var username = ""
    @State private var isAtLeast16 = false
    @State private var acceptedTerms = false
    @State private var busy = false
    @State private var error: String?
    @State private var info: String?
    @State private var choosingSharing = false

    private enum Field { case username, identifier, email, password }
    @FocusState private var focus: Field?

    private var trimmedEmail: String { email.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var problems: [String] {
        var list: [String] = []
        switch mode {
        case .register:
            if let p = SocialValidation.usernameProblem(username) { list.append(p) }
            if let p = SocialValidation.passwordProblem(password) { list.append(p) }
            if !trimmedEmail.isEmpty, let p = SocialValidation.emailProblem(trimmedEmail) { list.append(p) }
        case .login:
            if identifier.trimmingCharacters(in: .whitespaces).isEmpty { list.append(L("Vul je e-mailadres of gebruikersnaam in.")) }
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
            } else {
                form
            }
        }
        .interactiveDismissDisabled(busy)
    }

    private var form: some View {
        Form {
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
                        .submitLabel(.next)
                        .onSubmit { focus = .email }
                } footer: {
                    Text("Je gebruikersnaam is het enige wat vrienden van je zien; gebruik liever niet je volledige naam. Wachtwoord: minstens 12 tekens.")
                }

                Section {
                    TextField("E-mailadres (optioneel)", text: $email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .email)
                        .submitLabel(.done)
                } footer: {
                    Text("Alleen om je wachtwoord te herstellen. Je krijgt een link om het adres te bevestigen. Vrienden zien het nooit.")
                }

                Section {
                    Toggle("Ik ben 16 jaar of ouder", isOn: $isAtLeast16)
                    Toggle("Ik ga akkoord met de voorwaarden en de privacyverklaring", isOn: $acceptedTerms)
                    Link(destination: AppLinks.terms) { Label("Voorwaarden", systemImage: "doc.text") }
                    Link(destination: AppLinks.privacyPolicy) { Label("Privacyverklaring", systemImage: "hand.raised") }
                } footer: {
                    Text("Jonger dan 16? Gebruik FocusBlok dan gewoon zonder account; alles behalve Vrienden werkt hetzelfde. Welke apps je blokkeert, je schermtijd, taken en je parkeerlijst gaan nooit naar de server. Je account verwijder je altijd zelf in de app.")
                }
            } else {
                Section {
                    TextField("E-mailadres of gebruikersnaam", text: $identifier)
                        .textContentType(.username)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .identifier)
                        .submitLabel(.next)
                        .onSubmit { focus = .password }
                    SecureField("Wachtwoord", text: $password)
                        .textContentType(.password)
                        .focused($focus, equals: .password)
                        .submitLabel(.go)
                        .onSubmit { if canSubmit { submit() } }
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

            Section {
                Button(action: submit) {
                    HStack {
                        Spacer()
                        if busy { ProgressView() } else { Text(mode == .register ? L("Account maken") : L("Inloggen")).fontWeight(.semibold) }
                        Spacer()
                    }
                }
                .disabled(!canSubmit)

                if mode == .login {
                    Button("Wachtwoord vergeten?") { resetPassword() }
                        .disabled(busy)
                }
                Button(mode == .register ? L("Ik heb al een account") : L("Nog geen account? Maak er een")) {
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
        .onAppear { focus = mode == .register ? .username : .identifier }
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
                    try await social.register(username: username, password: password, email: email, isAtLeast16: isAtLeast16)
                    password = ""
                    Haptics.success()
                    choosingSharing = true
                case .login:
                    try await social.login(identifier: identifier, password: password)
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

    private func resetPassword() {
        let address = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard SocialValidation.emailProblem(address) == nil else {
            info = L("Vul hierboven het e-mailadres in dat je bij je account hebt bevestigd. Heb je geen e-mailadres gekoppeld, dan kan je wachtwoord helaas niet worden hersteld; maak dan een nieuw account.")
            return
        }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await social.requestPasswordReset(email: address)
                info = L("Als er een account bij dit adres hoort, krijg je een e-mail met een link om een nieuw wachtwoord te kiezen.")
            } catch {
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
                    HStack {
                        Spacer()
                        if busy { ProgressView() } else { Text(isOnboarding ? L("Klaar") : L("Bewaar")).fontWeight(.semibold) }
                        Spacer()
                    }
                }
                .disabled(busy || (!isOnboarding && sharing == social.sharing))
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
