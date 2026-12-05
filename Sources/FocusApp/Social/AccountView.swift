import SwiftUI

/// Je vriendenaccount: gebruikersnaam, wat je deelt, geblokkeerde mensen, wachtwoord, uitloggen en verwijderen.
struct AccountView: View {
    @EnvironmentObject private var social: SocialStore
    @Environment(\.dismiss) private var dismiss
    @State private var confirmLogout = false
    @State private var confirmLogoutAll = false
    @State private var exportURL: URL?
    @State private var busy = false
    @State private var info: String?

    var body: some View {
        List {
            if let me = social.me {
                Section {
                    HStack(spacing: Theme.Spacing.l) {
                        AvatarView(name: me.username, size: Theme.Size.avatarLarge, highlighted: true)
                        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                            Text(me.username).font(.title3.weight(.semibold))
                            Text(me.email ?? L("Geen e-mailadres")).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, Theme.Spacing.xs)
                    NavigationLink("Gebruikersnaam wijzigen") { UsernameView() }
                    NavigationLink(me.email == nil ? L("E-mailadres toevoegen") : L("E-mailadres wijzigen")) { EmailView() }
                } footer: {
                    Text("Vrienden zien alleen je gebruikersnaam, nooit je e-mailadres. Je gebruikersnaam kun je één keer per 30 dagen wijzigen.")
                }

                if let pending = me.pendingEmail {
                    Section {
                        Label("Bevestig \(pending) via de link in je e-mail.", systemImage: "envelope.badge")
                        Button("Stuur de link opnieuw") { resend() }.disabled(busy)
                    } footer: {
                        Text("Tot je het adres bevestigt, kun je er je wachtwoord niet mee herstellen.")
                    }
                }

                Section {
                    NavigationLink { SharingSettingsView() } label: {
                        LabeledContent("Wat je deelt", value: summary(me.sharing))
                    }
                    NavigationLink { BlockedUsersView() } label: {
                        Text("Geblokkeerd")
                    }
                }

                Section {
                    NavigationLink("Wachtwoord wijzigen") { ChangePasswordView() }
                    Button("Uitloggen") { confirmLogout = true }
                    Button("Uitloggen op alle apparaten") { confirmLogoutAll = true }
                }

                Section {
                    if let exportURL {
                        ShareLink(item: exportURL) { Label("Deel export (JSON)", systemImage: "square.and.arrow.up") }
                    } else {
                        Button { makeExport() } label: {
                            Label("Download mijn gegevens", systemImage: "arrow.down.doc")
                        }
                        .disabled(busy)
                    }
                } footer: {
                    Text("Alles wat de vriendenserver over je bewaart, als JSON-bestand. Het tijdelijke bestand wordt verwijderd als je dit scherm verlaat.")
                }

                Section {
                    NavigationLink { DeleteAccountView() } label: {
                        Text("Account verwijderen").foregroundStyle(Theme.Colors.critical)
                    }
                } footer: {
                    Text("Verwijdert je account en alles wat de vriendenserver over je weet. Je studieblokken, XP en instellingen op deze telefoon blijven staan.")
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(L("Account"))
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Uitloggen?", isPresented: $confirmLogout, titleVisibility: .visible) {
            Button("Uitloggen", role: .destructive) {
                Task {
                    await social.logout()
                    dismiss()
                }
            }
        } message: {
            Text("Je vrienden en ranglijst zie je weer als je opnieuw inlogt. Gegevens op deze telefoon blijven staan.")
        }
        .confirmationDialog("Overal uitloggen?", isPresented: $confirmLogoutAll, titleVisibility: .visible) {
            Button("Uitloggen op alle apparaten", role: .destructive) {
                Task {
                    do { try await social.logoutEverywhere() } catch { social.handle(error) }
                }
            }
        } message: {
            Text("Handig als je denkt dat iemand anders in je account zit. Verander daarna ook je wachtwoord.")
        }
        .alert(info ?? "", isPresented: Binding(get: { info != nil }, set: { if !$0 { info = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .onChange(of: social.isSignedIn) { signedIn in
            if !signedIn { dismiss() }
        }
        .onDisappear {
            exportURL = nil
            social.removeExportFile()
        }
    }

    private func resend() {
        busy = true
        Task {
            defer { busy = false }
            do {
                try await social.resendEmailVerification()
                info = L("We hebben een nieuwe link gestuurd.")
            } catch {
                info = error.localizedDescription
            }
        }
    }

    private func makeExport() {
        busy = true
        Task {
            defer { busy = false }
            do {
                exportURL = try await social.exportFile()
            } catch {
                info = error.localizedDescription
            }
        }
    }

    private func summary(_ sharing: SharingSettings) -> String {
        var parts: [String] = []
        if sharing.focusMinutes { parts.append(L("focustijd")) }
        if sharing.xp { parts.append(L("focus-XP")) }
        if sharing.streak { parts.append(L("streak")) }
        return parts.isEmpty ? L("Niets") : parts.joined(separator: ", ")
    }
}

struct UsernameView: View {
    @EnvironmentObject private var social: SocialStore
    @Environment(\.dismiss) private var dismiss
    @State private var username = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        Form {
            Section {
                TextField("Gebruikersnaam", text: $username)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .limitText($username, to: SocialValidation.usernameRange.upperBound)
            } footer: {
                Text(SocialValidation.usernameProblem(username) ?? L("Vrienden zien je nieuwe naam meteen."))
            }
            if let error {
                Section { Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(Theme.Colors.critical) }
            }
        }
        .navigationTitle(L("Gebruikersnaam"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Bewaar", action: save)
                    .disabled(busy || SocialValidation.usernameProblem(username) != nil
                              || SocialValidation.normalizedUsername(username) == social.me?.username)
            }
        }
        .onAppear { username = social.me?.username ?? "" }
    }

    private func save() {
        busy = true
        Task {
            defer { busy = false }
            do {
                try await social.updateUsername(username)
                dismiss()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

struct EmailView: View {
    @EnvironmentObject private var social: SocialStore
    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        Form {
            Section {
                TextField("E-mailadres", text: $email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } footer: {
                Text("Je krijgt een link om het adres te bevestigen. Pas daarna wordt het gekoppeld. Alleen gebruikt voor je wachtwoord herstellen.")
            }
            if let error {
                Section { Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(Theme.Colors.critical) }
            }
        }
        .navigationTitle(L("E-mailadres"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Bewaar", action: save)
                    .disabled(busy || SocialValidation.emailProblem(email) != nil)
            }
        }
        .onAppear { email = social.me?.pendingEmail ?? social.me?.email ?? "" }
    }

    private func save() {
        busy = true
        Task {
            defer { busy = false }
            do {
                try await social.updateEmail(email)
                dismiss()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

struct BlockedUsersView: View {
    @EnvironmentObject private var social: SocialStore

    var body: some View {
        List {
            Section {
                if social.blocked.isEmpty {
                    Text("Je hebt niemand geblokkeerd.").foregroundStyle(.secondary)
                }
                ForEach(social.blocked) { user in
                    HStack {
                        Text(user.username)
                        Spacer()
                        Button("Deblokkeer") {
                            Task {
                                do { try await social.unblock(user) } catch { social.handle(error) }
                            }
                        }
                        .buttonStyle(.borderless)
                    }
                }
            } footer: {
                Text("Wie je blokkeert, kan je niet vinden, geen verzoek sturen en ziet je niet in de ranglijst. Na deblokkeren zijn jullie geen vrienden; stuur zo nodig een nieuw verzoek.")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(L("Geblokkeerd"))
        .task { await social.loadBlocked() }
    }
}

struct ChangePasswordView: View {
    @EnvironmentObject private var social: SocialStore
    @Environment(\.dismiss) private var dismiss
    @State private var current = ""
    @State private var new = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        Form {
            Section {
                SecureField("Huidig wachtwoord", text: $current).textContentType(.password)
                SecureField("Nieuw wachtwoord", text: $new).textContentType(.newPassword)
            } footer: {
                Text(SocialValidation.passwordProblem(new) ?? L("Je wordt op alle andere apparaten uitgelogd."))
            }
            if let error {
                Section { Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(Theme.Colors.critical) }
            }
        }
        .navigationTitle(L("Wachtwoord"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Bewaar", action: save)
                    .disabled(busy || current.isEmpty || SocialValidation.passwordProblem(new) != nil)
            }
        }
    }

    private func save() {
        busy = true
        Task {
            defer { busy = false }
            do {
                try await social.changePassword(current: current, new: new)
                current = ""
                new = ""
                Haptics.success()
                dismiss()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

/// Account verwijderen in de app (App Store-richtlijn 5.1.1(v)). Vraagt het wachtwoord ter bevestiging.
struct DeleteAccountView: View {
    @EnvironmentObject private var social: SocialStore
    @State private var password = ""
    @State private var confirm = false
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        Form {
            Section("Dit wordt verwijderd") {
                Label("Je account, e-mailadres en wachtwoord", systemImage: "person.crop.circle.badge.xmark")
                Label("Alle cijfers die je deelde", systemImage: "chart.bar")
                Label("Je vrienden, verzoeken en uitnodigingen", systemImage: "person.2")
                Label("Wie je blokkeerde", systemImage: "hand.raised")
            }
            Section("Dit blijft op deze telefoon") {
                Label("Je studieblokken, XP, streak en instellingen", systemImage: "iphone")
            }
            Section {
                SecureField("Wachtwoord", text: $password).textContentType(.password)
            } footer: {
                Text("Verwijderen gebeurt direct en kan niet ongedaan worden gemaakt. Meldingen die je over anderen deed, bewaren we zonder je naam zolang dat nodig is voor de veiligheid van andere gebruikers.")
            }
            if let error {
                Section { Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(Theme.Colors.critical) }
            }
            Section {
                Button(role: .destructive) { confirm = true } label: {
                    HStack {
                        Spacer()
                        if busy { ProgressView() } else { Text("Verwijder mijn account").fontWeight(.semibold) }
                        Spacer()
                    }
                }
                .disabled(password.isEmpty || busy)
            }
        }
        .navigationTitle(L("Account verwijderen"))
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Account definitief verwijderen?", isPresented: $confirm, titleVisibility: .visible) {
            Button("Verwijder", role: .destructive, action: delete)
        }
    }

    private func delete() {
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do {
                try await social.deleteAccount(password: password)
                password = ""
                Haptics.success()
                // AccountView sluit zichzelf zodra je uitgelogd bent.
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
