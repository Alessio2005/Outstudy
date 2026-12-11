import SwiftUI

// De ranglijst is een eigen tab (de competitie staat centraal). Beloningen (level, prestaties,
// accentkleuren) zitten dan onder Meer en achter de levelkaart op Vandaag. Zonder vriendenserver
// (en zonder demo) blijft het tabblad Beloningen zoals het was en is de ranglijst onzichtbaar.

/// Tabblad Ranglijst.
struct LeaderboardTab: View {
    var body: some View {
        NavigationStack { FriendsView() }
    }
}

/// Rij bovenaan Meer: Beloningen, als die niet meer een eigen tab hebben.
struct RewardsMoreSection: View {
    @EnvironmentObject private var social: SocialStore

    var body: some View {
        if social.isEnabled {
            Section {
                NavigationLink { RewardsView() } label: {
                    Label("Level, prestaties en kleuren", systemImage: "rosette")
                }
            }
        }
    }
}

/// Kaart op Vandaag: jouw plek op de ranglijst, of een uitnodiging om mee te doen.
struct RankSummaryCard: View {
    @EnvironmentObject private var social: SocialStore
    var openLeaderboard: () -> Void

    private var myEntry: LeaderboardEntry? { social.leaderboard?.entries.first(where: \.isMe) }

    var body: some View {
        if social.isEnabled {
            Button {
                Haptics.tap()
                openLeaderboard()
            } label: {
                Card {
                    HStack(spacing: Theme.Spacing.l) {
                        Image(systemName: "trophy.fill")
                            .font(.title)
                            .foregroundStyle(.tint)
                            .frame(width: 44)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                            if social.isSignedIn, let board = social.leaderboard, let me = myEntry {
                                Text("#\(me.rank) van \(board.entries.count)")
                                    .font(.title3.weight(.bold).monospacedDigit())
                                Text("\(board.metric.title) · \(board.period.title)")
                                    .font(.subheadline).foregroundStyle(.secondary)
                                if let next = board.entries.last(where: { $0.rank < me.rank }) {
                                    Text("Nog \(board.metric.format(next.value - me.value)) tot \(next.user.username)")
                                        .font(.footnote).foregroundStyle(.secondary)
                                } else if board.entries.count > 1 {
                                    Text("Jij staat bovenaan. Houd het vast!")
                                        .font(.footnote).foregroundStyle(.secondary)
                                }
                            } else if social.isSignedIn && !social.hasLoaded {
                                // Nog aan het laden: dezelfde vorm als de kaart met je plek.
                                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                                    Text(verbatim: "#0 / 00").font(.title3.weight(.bold))
                                    Text(verbatim: "xxxxxxxxx · xxxx").font(.subheadline)
                                }
                                .skeleton()
                            } else if social.isSignedIn {
                                Text("Ranglijst").font(.headline)
                                Text("Voeg vrienden toe en kijk wie het meest focust.")
                                    .font(.subheadline).foregroundStyle(.secondary)
                            } else {
                                Text("Daag je vrienden uit").font(.headline)
                                Text("Vergelijk je focustijd met vrienden op de ranglijst. Een account is optioneel.")
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                }
            }
            .buttonStyle(.plain)
            .task { await social.start() }
        }
    }
}
