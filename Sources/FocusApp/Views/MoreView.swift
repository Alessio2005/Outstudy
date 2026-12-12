import FamilyControls
import SwiftUI

/// Profielblad achter de knop rechtsboven: alles wat geen bestemming is (blokkeren, parkeerlijst,
/// beloningen, instellingen, privacy). Vervangt de vroegere tabs Blokkeren en Meer.
struct MoreView: View {
    @EnvironmentObject private var social: SocialStore
    @Environment(\.dismiss) private var dismiss
    /// Opent meteen Blokkeren, bijv. vanuit "Kies wat op slot gaat" op Vandaag.
    @State private var showBlocking: Bool

    init(opensBlocking: Bool = false) {
        _showBlocking = State(initialValue: opensBlocking)
    }

    var body: some View {
        NavigationStack {
            List {
                PlusMoreSection()
                Section {
                    NavigationLink { BlockingView() } label: {
                        ProfileRow(title: "Blokkeren", detail: "Kies welke apps en websites op slot gaan.", systemImage: "lock") // l10n-ok: LocalizedStringKey, SwiftUI vertaalt zelf
                    }
                    NavigationLink { NotesView() } label: {
                        ProfileRow(title: "Parkeerlijst", detail: "Gedachten die je tijdens een blok bewaart voor later.", systemImage: "tray") // l10n-ok: LocalizedStringKey, SwiftUI vertaalt zelf
                    }
                    NavigationLink { EnergySettingsView() } label: {
                        ProfileRow(title: "Energie", detail: "Zie hoe je geslapen hebt en krijg een voorstel voor je blokduur.", systemImage: "bed.double") // l10n-ok: LocalizedStringKey, SwiftUI vertaalt zelf
                    }
                } header: {
                    Text("Studeren")
                }
                Section {
                    if social.isEnabled && social.isSignedIn {
                        NavigationLink { AccountView() } label: { Label("Account", systemImage: "person.crop.circle") }
                    }
                    NavigationLink { SettingsView() } label: { Label("Instellingen", systemImage: "gearshape") }
                    NavigationLink { PrivacyView() } label: { Label("Privacy en je gegevens", systemImage: "hand.raised") }
                    NavigationLink { CreditsView() } label: { Label("Over Outstudy", systemImage: "info.circle") }
                }
            }
            .navigationTitle(L("Profiel"))
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $showBlocking) { BlockingView() }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Klaar") { dismiss() }
                        .confirmationTint()
                }
            }
        }
    }
}

/// Regel in het profielblad met een korte uitleg eronder, zodat je weet wat je er vindt.
private struct ProfileRow: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let systemImage: String

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(title)
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: systemImage)
        }
        .accessibilityElement(children: .combine)
    }
}

struct NotesView: View {
    @EnvironmentObject private var store: AppStore
    @State private var text = ""

    var body: some View {
        List {
            Section {
                HStack {
                    TextField("Nieuwe gedachte", text: $text)
                        .limitText($text, to: InputLimits.note)
                        .onSubmit(add)
                    Button(action: add) {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Toevoegen")
                    .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } footer: {
                Text("Pak je geparkeerde gedachten op na je blok.")
            }
            Section {
                if store.notes.isEmpty {
                    EmptyStateView(systemImage: "tray", title: L("Niets geparkeerd"),
                                   message: L("Gedachten die je tijdens een blok parkeert, verschijnen hier."))
                        .listRowBackground(Color.clear)
                }
                ForEach(store.notes.sorted { !$0.done && $1.done }) { note in
                    Button { store.toggle(note) } label: {
                        HStack {
                            Image(systemName: note.done ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(note.done ? Theme.Colors.accent : .secondary)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading) {
                                Text(note.text).strikethrough(note.done).foregroundStyle(note.done ? .secondary : .primary)
                                Text(note.createdAt.appFormatted(date: .abbreviated, time: .shortened))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .accessibilityAddTraits(note.done ? .isSelected : [])
                    .swipeActions {
                        Button(role: .destructive) { store.delete(note) } label: { Label("Verwijder", systemImage: "trash") }
                    }
                }
            }
        }
        .navigationTitle(L("Parkeerlijst"))
    }

    private func add() {
        store.park(text)
        text = ""
    }
}

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var screenTime: ScreenTimeManager
    @EnvironmentObject private var social: SocialStore
    @EnvironmentObject private var energy: EnergyStore
    @EnvironmentObject private var studyPlan: StudyPlanStore
    @State private var nickname = ""
    @State private var confirmWipe = false
    @State private var confirmStop = false
    @State private var exportURL: URL?
    @State private var showTaskName = false
    @State private var wipeMessage: String?
    @State private var reviewNeedsSettings = false

    private var statusText: String {
        switch screenTime.authorizationStatus {
        case .approved: return L("Toegestaan")
        case .denied: return L("Geweigerd")
        case .notDetermined: return L("Nog niet gevraagd")
        default: return L("Onbekend")
        }
    }

    var body: some View {
        Form {
            Section("Rechten") {
                LabeledContent("Schermtijd", value: statusText)
                if !screenTime.isAuthorized {
                    Button("Toestemming vragen") { Task { await screenTime.requestAuthorization() } }
                }
                Button("Meldingen toestaan") { AppStore.requestNotificationPermission() }
            }

            Section {
                Toggle("Weekoverzicht-herinnering", isOn: Binding(
                    get: { store.prefs.weeklyReviewOn },
                    set: { on in
                        Task {
                            let isOn = await store.setWeeklyReview(on)
                            reviewNeedsSettings = on && !isOn
                        }
                    }
                ))
                if reviewNeedsSettings {
                    Text("Meldingen staan uit voor Outstudy. Zet ze aan in de iOS-instellingen om deze herinnering te krijgen.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button("Open iOS-instellingen") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                }
            } header: {
                Text("Herinneringen")
            } footer: {
                Text("Staat standaard uit. Eén melding per week, op zondag, zonder taak of cijfers erin. Je kunt hem hier altijd weer uitzetten.")
            }

            Section {
                Picker("Taal", selection: Binding(
                    get: { AppLanguage.chosen ?? "" },
                    set: { code in
                        MainTabs.pendingProfile = true
                        AppLanguage.set(code.isEmpty ? nil : code)
                    }
                )) {
                    Text("Zoals iPhone").tag("")
                    ForEach(AppLanguage.supported, id: \.self) { code in
                        Text(verbatim: AppLanguage.nativeName(code)).tag(code)
                    }
                }
                Button("Taal kiezen in iOS-instellingen") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
            } header: {
                Text("Taal")
            } footer: {
                Text("Standaard gebruikt de app de taal van je iPhone. Kies je hier een andere taal, dan geldt die ook voor meldingen en het blokkeerscherm.")
            }

            // Geen eigen licht/donker-keuze: de app volgt altijd de weergave van iOS
            // (HIG, Dark Mode: "Avoid offering an app-specific appearance setting").
            Section("Naam") {
                TextField("Je naam (voor de begroeting)", text: $nickname)
                    .limitText($nickname, to: InputLimits.nickname)
                Button("Naam opslaan") {
                    let name = InputLimits.clean(nickname, to: InputLimits.nickname)
                    store.updateProfile { $0.nickname = name }
                }
            }

            Section {
                Toggle("Taak tonen in meldingen en blokkeerscherm", isOn: Binding(
                    get: { showTaskName },
                    set: { value in
                        showTaskName = value
                        FocusShared.showTaskName = value
                    }
                ))
            } header: {
                Text("Privacy")
            } footer: {
                Text("Meldingen kunnen op je vergrendelscherm staan en anderen kunnen meekijken op je blokkeerscherm. Staat dit uit, dan zie je daar alleen algemene teksten zoals \"Ronde 2 begint\".")
            }

            Section {
                Button("Alle limieten en vaste tijden uitzetten", role: .destructive) { confirmStop = true }
            } footer: {
                Text("Noodknop: stopt alle limieten en vaste studietijden en heft hun blokkades op.")
            }

            Section {
                if let exportURL {
                    ShareLink(item: exportURL) { Label("Deel export (JSON)", systemImage: "square.and.arrow.up") }
                } else {
                    Button { makeExport() } label: { Label("Exporteer mijn gegevens (JSON)", systemImage: "doc.badge.arrow.up") }
                }
                NavigationLink("Wat staat er op deze telefoon?") { PrivacyView() }
                Button("Uitleg opnieuw bekijken") { store.updateProfile { $0.onboardingDone = false } }
                Button("Alle gegevens wissen", role: .destructive) { confirmWipe = true }
            } header: {
                Text("Gegevens")
            } footer: {
                Text("Alles staat alleen op deze telefoon. Alleen met een vriendenaccount gaan de totalen die jij kiest naar de vriendenserver. De export bevat je profiel, blokken, taken en parkeerlijst en wordt verwijderd zodra je dit scherm verlaat.")
            }
        }
        .navigationTitle(L("Instellingen"))
        .onAppear {
            nickname = store.profile.nickname
            showTaskName = FocusShared.showTaskName
        }
        .onDisappear {
            // De export is alleen bedoeld om direct te delen: niet langer bewaren dan nodig.
            exportURL = nil
            store.removeExport()
        }
        .confirmationDialog("Alles uitzetten?", isPresented: $confirmStop, titleVisibility: .visible) {
            Button("Uitzetten", role: .destructive) { screenTime.stopEverything() }
        }
        .confirmationDialog("Alles wissen?", isPresented: $confirmWipe, titleVisibility: .visible) {
            Button("Wissen", role: .destructive) { wipe() }
        } message: {
            Text("Je blokken, taken, XP, seizoenen, doelen, lijsten, vaste studietijden, parkeerlijst, meldingen en exports worden verwijderd en je wordt uitgelogd bij Vrienden. Dit kan niet ongedaan worden. Je vriendenaccount verwijder je bij Vrienden > Account.")
        }
        .alert(wipeMessage ?? "", isPresented: Binding(
            get: { wipeMessage != nil },
            set: { if !$0 { wipeMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        }
    }

    private func makeExport() {
        do {
            exportURL = try store.makeExport()
        } catch {
            wipeMessage = L("Exporteren is mislukt: \(error.localizedDescription)")
        }
    }

    private func wipe() {
        exportURL = nil
        do {
            try store.wipeAll()
            wipeMessage = L("Alle gegevens zijn gewist.")
        } catch {
            wipeMessage = error.localizedDescription
        }
        nickname = ""
        studyPlan.reload()
        showTaskName = FocusShared.showTaskName
        screenTime.reload()
        energy.reset()
        // Inloggegevens uit de Keychain halen. Het account op de server blijft bestaan.
        Task { await social.logout() }
    }
}

struct CreditsView: View {
    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "–"
    }

    var body: some View {
        List {
            Section {
                VStack(spacing: Theme.Spacing.xs) {
                    Text("Outstudy").font(.title2.bold())
                    Text("Versie \(version)").font(.subheadline).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, Theme.Spacing.s)
                .listRowBackground(Color.clear)
                .accessibilityElement(children: .combine)
            }

            Section {
                Text("Alessio")
                Text("Isabelle")
                Text("Ties")
            } header: {
                Text("Gemaakt door")
            } footer: {
                Text("Saxion Deventer, Design Challenge")
            }

            Section("Onze ontwerpvraag") {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    Text("Hoe kunnen we studenten helpen om tijdens het zelfstandig studeren praktische strategieën toe te passen, zodat hun telefoon hen minder afleidt?")
                    Text("Outstudy is ontworpen voor studenten zoals onze persona Sam: wie de strategieën wel kent, maar ze niet altijd toepast. Telefoonvrije blokken met één duidelijke taak, een parkeerlijst voor lastige vragen en een beloning na afloop.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Text("Met dank aan iedereen die meedeed aan onze interviews en brainstormsessie.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .padding(.vertical, Theme.Spacing.xs)
            }

            Section("Techniek") {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    Text("Gebouwd met Swift, SwiftUI en Apple's Screen Time API (FamilyControls, ManagedSettings en DeviceActivity).")
                    Text("Ideeën opgedaan bij de open-source apps Rewire en Reef. Er is geen code uit deze apps overgenomen.")
                    Text("Code geschreven met hulp van Claude (Anthropic).")
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.vertical, Theme.Spacing.xs)
            }

            Section {
                NavigationLink("Privacy en je gegevens") { PrivacyView() }
                Link("Privacyverklaring (website)", destination: AppLinks.privacyPolicy)
                Link("Hulp en contact", destination: AppLinks.support)
            } footer: {
                Text("Outstudy heeft geen account en geen internetverbinding nodig. Je blokken, notities en beloningen staan alleen op deze telefoon. Een vriendenaccount is optioneel.")
            }
        }
        .navigationTitle(L("Over"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
