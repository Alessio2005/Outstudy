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
    @State private var email = ""
    @State private var password = ""
    @State private var username = ""
    @State private var acceptedPrivacy = false
    @State private var busy = false
    @State private var error: String?
    @State private var info: String?
    @State private var choosingSharing = false

    private enum Field { case username, email, password }
    @FocusState private var focus: Field?

    private var problems: [String] {
        var list: [String] = []
        if mode == .register, let p = SocialValidation.usernameProblem(username) { list.append(p) }
        if let p = SocialValidation.emailProblem(email) { list.append(p) }
        if mode == .register, let p = SocialValidation.passwordProblem(password) { list.append(p) }
        if mode == .login, password.isEmpty { list.append("Vul je wachtwoord in.") }
        return list
    }

    private var canSubmit: Bool {
        problems.isEmpty && !busy && (mode == .login || acceptedPrivacy)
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
                        .onSubmit { focus = .email }
                        .limitText($username, to: SocialValidation.usernameRange.upperBound)
                } footer: {
                    Text("Dit is de enige naam die vrienden zien. 3 tot 20 tekens: letters, cijfers, punt of liggend streepje. Gebruik liever niet je volledige naam.")
                }
            }

            Section {
                TextField("E-mailadres", text: $email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focus, equals: .email)
                    .submitLabel(.next)
                    .onSubmit { focus = .password }
                SecureField("Wachtwoord", text: $password)
                    .textContentType(mode == .register ? .newPassword : .password)
                    .focused($focus, equals: .password)
                    .submitLabel(.go)
                    .onSubmit { if canSubmit { submit() } }
            } footer: {
                if mode == .register {
                    Text("Minstens 10 tekens. Je e-mailadres is alleen voor inloggen en een nieuw wachtwoord; vrienden zien het nooit.")
                }
            }

            if mode == .register {
                Section {
                    Toggle(isOn: $acceptedPrivacy) {
                        Text("Ik heb de privacyverklaring gelezen en ga akkoord")
                    }
                    Link(destination: SocialConfig.privacyPolicyURL) {
                        Label("Privacyverklaring lezen", systemImage: "doc.text")
                    }
                } footer: {
                    Text("FocusBlok deelt alleen de totalen die jij kiest. Welke apps je blokkeert, je schermtijd, taken, vakken en je parkeerlijst blijven altijd op deze telefoon. Je kunt je account altijd verwijderen in de app.")
                }
            }

            if let error {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(Theme.Colors.critical)
                }
            } else if !email.isEmpty || !password.isEmpty, let first = problems.first {
                Section {
                    Text(first).font(.footnote).foregroundStyle(.secondary)
                }
            }

            Section {
                Button(action: submit) {
                    HStack {
                        Spacer()
                        if busy { ProgressView() } else { Text(mode == .register ? "Account maken" : "Inloggen").fontWeight(.semibold) }
                        Spacer()
                    }
                }
                .disabled(!canSubmit)

                if mode == .login {
                    Button("Wachtwoord vergeten?") { resetPassword() }
                        .disabled(SocialValidation.emailProblem(email) != nil || busy)
                }
                Button(mode == .register ? "Ik heb al een account" : "Nog geen account? Maak er een") {
                    mode = mode == .register ? .login : .register
                    error = nil
                }
            }
        }
        .navigationTitle(mode == .register ? "Account maken" : "Inloggen")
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
        .onAppear { focus = mode == .register ? .username : .email }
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
                    try await social.register(email: email, password: password, username: username)
                    password = ""
                    Haptics.success()
                    choosingSharing = true
                case .login:
                    try await social.login(email: email, password: password)
                    password = ""
                    Haptics.success()
                    await social.syncStats(sessions: store.focusMinutesPerSession, xp: store.profile.xp,
                                           streak: store.currentStreak, force: true)
                    dismiss()
                }
            } catch {
                Haptics.warning()
                self.error = error.localizedDescription
            }
        }
    }

    private func resetPassword() {
        busy = true
        Task {
            defer { busy = false }
            do {
                try await social.requestPasswordReset(email: email)
                info = "Als er een account bij dit adres hoort, krijg je een e-mail met een link om een nieuw wachtwoord te kiezen."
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
                        Text("Minuten per dag en je totaal").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Toggle(isOn: $sharing.xp) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                        Text("XP en level")
                        Text("Je totale XP").font(.footnote).foregroundStyle(.secondary)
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
                        if busy { ProgressView() } else { Text(isOnboarding ? "Klaar" : "Bewaar").fontWeight(.semibold) }
                        Spacer()
                    }
                }
                .disabled(busy || (!isOnboarding && sharing == social.sharing))
            }
        }
        .navigationTitle("Wat je deelt")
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
                try await social.updateSharing(sharing, sessions: store.focusMinutesPerSession,
                                               xp: store.profile.xp, streak: store.currentStreak)
                Haptics.success()
                onDone?()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
