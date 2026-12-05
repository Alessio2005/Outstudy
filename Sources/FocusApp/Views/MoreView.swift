import FamilyControls
import SwiftUI

struct MoreView: View {
    var body: some View {
        NavigationStack {
            List {
                FriendsMoreSection()
                Section {
                    NavigationLink { NotesView() } label: { Label("Parkeerlijst", systemImage: "tray") }
                    NavigationLink { SettingsView() } label: { Label("Instellingen", systemImage: "gearshape") }
                    NavigationLink { PrivacyView() } label: { Label("Privacy en je gegevens", systemImage: "hand.raised") }
                    NavigationLink { CreditsView() } label: { Label("Over FocusBlok", systemImage: "info.circle") }
                }
            }
            .navigationTitle("Meer")
        }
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
                    EmptyStateView(systemImage: "tray", title: "Niets geparkeerd",
                                   message: "Gedachten die je tijdens een blok parkeert, verschijnen hier.")
                        .listRowBackground(Color.clear)
                }
                ForEach(store.notes.sorted { !$0.done && $1.done }) { note in
                    Button { store.toggle(note) } label: {
                        HStack {
                            Image(systemName: note.done ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(note.done ? Color.accentColor : .secondary)
                            VStack(alignment: .leading) {
                                Text(note.text).strikethrough(note.done).foregroundStyle(note.done ? .secondary : .primary)
                                Text(note.createdAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .swipeActions {
                        Button(role: .destructive) { store.delete(note) } label: { Label("Verwijder", systemImage: "trash") }
                    }
                }
            }
        }
        .navigationTitle("Parkeerlijst")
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
    @State private var nickname = ""
    @State private var confirmWipe = false
    @State private var confirmStop = false
    @State private var exportURL: URL?
    @State private var showTaskName = false
    @State private var wipeMessage: String?

    private var statusText: String {
        switch screenTime.authorizationStatus {
        case .approved: return "Toegestaan"
        case .denied: return "Geweigerd"
        case .notDetermined: return "Nog niet gevraagd"
        default: return "Onbekend"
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

            Section("Weergave") {
                Picker("Thema", selection: Binding(
                    get: { store.profile.darkMode },
                    set: { value in store.updateProfile { $0.darkMode = value } }
                )) {
                    Text("Systeem").tag(0)
                    Text("Licht").tag(1)
                    Text("Donker").tag(2)
                }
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
        .navigationTitle("Instellingen")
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
            Text("Je blokken, taken, XP, munten, streak, lijsten, vaste studietijden, parkeerlijst, meldingen en exports worden verwijderd en je wordt uitgelogd bij Vrienden. Dit kan niet ongedaan worden. Je vriendenaccount verwijder je bij Vrienden > Account.")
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
            wipeMessage = "Exporteren is mislukt: \(error.localizedDescription)"
        }
    }

    private func wipe() {
        exportURL = nil
        do {
            try store.wipeAll()
            wipeMessage = "Alle gegevens zijn gewist."
        } catch {
            wipeMessage = error.localizedDescription
        }
        nickname = ""
        showTaskName = FocusShared.showTaskName
        screenTime.reload()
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
                    Text("FocusBlok").font(.title2.bold())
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
                    Text("FocusBlok is ontworpen voor studenten zoals onze persona Sam: wie de strategieën wel kent, maar ze niet altijd toepast. Telefoonvrije blokken met één duidelijke taak, een parkeerlijst voor lastige vragen en een beloning na afloop.")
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
                Text("FocusBlok heeft geen account en geen internetverbinding nodig. Je blokken, notities en beloningen staan alleen op deze telefoon. Een vriendenaccount is optioneel.")
            }
        }
        .navigationTitle("Over")
        .navigationBarTitleDisplayMode(.inline)
    }
}
