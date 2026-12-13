import SwiftUI

/// Tweede stap bij "Doorgaan met Apple of Google" voor iemand die nog geen account heeft: gebruikersnaam kiezen,
/// leeftijd en voorwaarden bevestigen. Dezelfde regels als bij een account met wachtwoord (zie AuthView).
struct SocialSignupView: View {
    let credential: SocialCredential
    var onCreated: () -> Void
    var onCancel: () -> Void

    @EnvironmentObject private var social: SocialStore
    @State private var username = ""
    @State private var isAtLeast16 = false
    @State private var acceptedTerms = false
    @State private var busy = false
    @State private var error: String?
    @FocusState private var focused: Bool

    private var problem: String? { SocialValidation.newUsernameProblem(username) }
    private var canSubmit: Bool { problem == nil && isAtLeast16 && acceptedTerms && !busy }

    var body: some View {
        Form {
            Section {
                TextField("Gebruikersnaam", text: $username)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focused)
                    .submitLabel(.done)
                    .limitText($username, to: SocialValidation.usernameRange.upperBound)
            } footer: {
                Text("Je Apple- of Google-account heeft nog geen Outstudy-account. Je gebruikersnaam is het enige wat vrienden van je zien; gebruik liever niet je volledige naam.")
            }

            Section {
                Toggle("Ik ben 16 jaar of ouder", isOn: $isAtLeast16)
                Toggle("Ik ga akkoord met de voorwaarden en de privacyverklaring", isOn: $acceptedTerms)
                Link(destination: AppLinks.terms) { Label("Voorwaarden", systemImage: "doc.text") }
                Link(destination: AppLinks.privacyPolicy) { Label("Privacyverklaring", systemImage: "hand.raised") }
            } footer: {
                Text("Jonger dan 16? Gebruik Outstudy dan gewoon zonder account; alles behalve Vrienden werkt hetzelfde. Welke apps je blokkeert, je schermtijd, taken en je parkeerlijst gaan nooit naar de server. Je account verwijder je altijd zelf in de app.")
            }

            if let error {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(Theme.Colors.critical)
                }
            } else if !username.isEmpty, let problem {
                Section { Text(problem).font(.footnote).foregroundStyle(.secondary) }
            }

            Section {
                Button(action: submit) {
                    Group {
                        if busy { ProgressView().tint(Theme.Colors.onAccent) } else { Text("Account maken") }
                    }
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: Theme.Size.primaryButtonHeight - 14)
                }
                .primaryButtonStyle()
                .disabled(!canSubmit)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
        }
        .navigationTitle(L("Account maken"))
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annuleer", action: onCancel).disabled(busy)
            }
        }
        .onAppear { focused = true }
    }

    private func submit() {
        guard canSubmit else { return }
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do {
                try await social.socialLogin(credential, signup: SocialSignup(username: username, isAtLeast16: isAtLeast16))
                Haptics.success()
                onCreated()
            } catch {
                Haptics.warning()
                self.error = error.localizedDescription
            }
        }
    }
}
