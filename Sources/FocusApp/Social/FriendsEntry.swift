import SwiftUI

// Ingangen naar Vrienden. Er komt geen zesde tab bij: Vrienden zit in de toolbar van Beloningen
// en bovenaan Meer. Zonder vriendenserver (en zonder demo) zijn ze onzichtbaar.

/// Knop rechtsboven in Beloningen.
struct FriendsToolbarButton: View {
    @EnvironmentObject private var social: SocialStore

    var body: some View {
        if social.isEnabled {
            NavigationLink { FriendsView() } label: {
                Label(social.incomingCount > 0 ? L("Vrienden, \(social.incomingCount) nieuwe verzoeken") : L("Vrienden"),
                      systemImage: "person.2")
            }
        }
    }
}

/// Rij bovenaan Meer.
struct FriendsMoreSection: View {
    @EnvironmentObject private var social: SocialStore

    var body: some View {
        if social.isEnabled {
            Section {
                NavigationLink { FriendsView() } label: {
                    Label("Vrienden en ranglijst", systemImage: "person.2")
                }
                .badge(social.incomingCount)
            } footer: {
                if !social.isSignedIn {
                    Text("Optioneel, met een account. Je kiest zelf welke totalen je deelt.")
                }
            }
        }
    }
}
