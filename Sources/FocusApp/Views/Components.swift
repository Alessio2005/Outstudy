import SwiftUI

// Herbruikbare bouwstenen van het Outstudy-designsysteem. Zie Theme.swift voor kleuren,
// ruimte en typografie. Gebruik waar het kan gewoon List/Form; deze componenten zijn voor
// schermen met kaarten (zoals Vandaag, Inzicht en Beloningen) en voor het leaderboard.

// MARK: - Schermen en kaarten

/// Scrollend scherm met de gegroepeerde systeemachtergrond, voor schermen met kaarten.
struct ScrollScreen<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) { content }
                .padding(.horizontal, Theme.Spacing.screen)
                .padding(.vertical, Theme.Spacing.s)
        }
        .background(Theme.Colors.background)
    }
}

/// Een rustig vlak zonder rand of schaduw, met een optionele kop zoals een List-sectie.
struct Card<Content: View>: View {
    var title: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            if let title {
                Text(title)
                    .font(Theme.Typography.sectionTitle)
                    .accessibilityAddTraits(.isHeader)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.l)
        .background(Theme.Colors.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
    }
}

// MARK: - Metrieken

/// Eén getal met een label eronder, zoals in Fitness of Gezondheid.
struct Metric: Identifiable {
    let value: String
    let label: String
    var id: String { label }
}

/// Een rij metrieken in één kaart, gescheiden door dunne lijnen. Geen gekleurde vlakken.
struct MetricRow: View {
    let metrics: [Metric]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(metrics.enumerated()), id: \.element.id) { index, metric in
                if index > 0 {
                    Divider().padding(.vertical, Theme.Spacing.xs)
                }
                VStack(spacing: Theme.Spacing.xxs) {
                    Text(metric.value)
                        .font(Theme.Typography.metric)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(metric.label)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, Theme.Spacing.m)
        .padding(.horizontal, Theme.Spacing.s)
        .background(Theme.Colors.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
    }
}

// MARK: - Knoppen

extension View {
    /// Grote hoofdknop over de volle breedte (één per scherm): massief inkt, omgekeerde tekst.
    func primaryButtonStyle() -> some View {
        buttonStyle(InkButtonStyle())
    }

    /// Tweede knop naast of onder een hoofdknop: Liquid Glass (iOS 26) of grijs omrand vlak.
    func secondaryButtonStyle() -> some View {
        glassButtonStyle()
            .controlSize(.large)
            .buttonBorderShape(.capsule)
    }

    /// Kleine hoofdknop in een kaart (bijv. "Geef toegang"). Zelfde inkt als de grote hoofdknop.
    func compactPrimaryButtonStyle() -> some View {
        buttonStyle(InkButtonStyle())
            .font(.subheadline.weight(.semibold))
    }
}

/// Label voor een hoofdknop: volle breedte en minimaal 50 punten hoog.
struct PrimaryButtonLabel: View {
    let title: String
    var systemImage: String?

    init(_ title: String, systemImage: String? = nil) {
        self.title = title
        self.systemImage = systemImage
    }

    var body: some View {
        Group {
            if let systemImage {
                Label(title, systemImage: systemImage)
            } else {
                Text(title)
            }
        }
        .font(.body.weight(.semibold))
        .frame(maxWidth: .infinity, minHeight: Theme.Size.primaryButtonHeight - 14)
    }
}

// MARK: - Lijstrijen

/// Rij met een SF Symbol in inkt, een titel en een uitleg. Voor onboarding en uitleg.
struct FeatureRow: View {
    let systemImage: String
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.l) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(title).font(.headline)
                Text(text).font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Melding binnen een scherm (bijv. ontbrekende toestemming). Neutraal vlak met één actie.
struct NoticeCard: View {
    let systemImage: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        Card {
            Label(title, systemImage: systemImage).font(.headline)
            Text(message).font(.subheadline).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .compactPrimaryButtonStyle()
                    .frame(minHeight: Theme.Size.minTapTarget)
                    .padding(.top, Theme.Spacing.xs)
            }
        }
    }
}

/// Lege toestand (zoals `ContentUnavailableView`, maar ook voor iOS 16).
struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: Theme.Spacing.s) {
            Image(systemName: systemImage)
                .font(.largeTitle)
                .foregroundStyle(.secondary)
                .padding(.bottom, Theme.Spacing.xs)
                .accessibilityHidden(true)
            Text(title).font(.title3.weight(.semibold))
            Text(message).font(.subheadline).foregroundStyle(.secondary)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .glassButtonStyle()
                    .buttonBorderShape(.capsule)
                    .padding(.top, Theme.Spacing.s)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Spacing.xxl)
        .padding(.horizontal, Theme.Spacing.l)
    }
}

// MARK: - Mensen (voor vrienden en leaderboard)

/// Ronde avatar met initialen op een neutraal vlak. Geen profielfoto's of gekleurde rondjes.
struct AvatarView: View {
    let name: String
    var size: CGFloat = Theme.Size.avatar
    var highlighted = false

    private var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first.map(String.init) }.joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }

    var body: some View {
        Text(initials)
            .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
            .foregroundStyle(highlighted ? Theme.Colors.onAccent : Color.secondary)
            .frame(width: size, height: size)
            .background(highlighted ? AnyShapeStyle(.tint) : AnyShapeStyle(Theme.Colors.fill), in: Circle())
            .accessibilityHidden(true)
    }
}

/// Eén regel in een ranglijst: plaats, avatar, naam, detail en waarde.
/// Bedoeld voor gebruik binnen een `List`; de eigen regel krijgt de accentkleur in de avatar.
struct RankRow: View {
    let rank: Int
    let name: String
    var detail: String?
    let value: String
    var isCurrentUser = false

    var body: some View {
        HStack(spacing: Theme.Spacing.m) {
            Text("\(rank)")
                .font(.body.weight(rank <= 3 ? .semibold : .regular))
                .monospacedDigit()
                .foregroundStyle(rank <= 3 ? .primary : .secondary)
                .frame(minWidth: 24, alignment: .trailing)
            AvatarView(name: name, size: Theme.Size.avatarSmall, highlighted: isCurrentUser)
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(isCurrentUser ? L("\(name) (jij)", comment: "Eigen regel in de ranglijst") : name)
                    .font(.body.weight(isCurrentUser ? .semibold : .regular))
                    .lineLimit(1)
                if let detail {
                    Text(detail).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: Theme.Spacing.s)
            Text(value)
                .font(.body.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .frame(minHeight: Theme.Size.minTapTarget)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let who = isCurrentUser ? L("\(name) (jij)", comment: "Eigen regel in de ranglijst") : name
        var parts = [L("Plaats \(rank)", comment: "VoiceOver, ranglijst"), who, value]
        if let detail { parts.append(detail) }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Voortgang

/// Ring die laat zien hoeveel van de huidige fase voorbij is. Respecteert Reduce Motion.
struct ProgressRing: View {
    let progress: Double
    var lineWidth: CGFloat = 10
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle().stroke(Theme.Colors.fill, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(.tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .linear(duration: 0.5), value: progress)
        }
        .accessibilityHidden(true)
    }
}

/// Level als getal in een voortgangsring (accentkleur). Vervangt de plant: sober en competitief.
struct LevelBadge: View {
    let level: Int
    let progress: Double

    var body: some View {
        ZStack {
            Circle().stroke(Theme.Colors.fill, lineWidth: 6)
            Circle()
                .trim(from: 0, to: max(0.02, min(progress, 1)))
                .stroke(.tint, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(level)") // l10n-ok
                .font(.title2.weight(.bold).monospacedDigit())
        }
        .accessibilityElement()
        .accessibilityLabel(L("Level \(level)"))
        .accessibilityValue(L("\(Int((progress * 100).rounded())) procent naar het volgende level"))
    }
}

// MARK: - Opmaak

func formatClock(_ seconds: TimeInterval) -> String {
    let s = max(Int(seconds.rounded(.up)), 0)
    let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%02d:%02d", m, sec)
}

func formatMinutes(_ minutes: Int) -> String {
    if minutes >= 60 && minutes % 60 == 0 {
        return L("\(minutes / 60) u", comment: "Duur in hele uren, kort")
    }
    return minutes >= 60
        ? L("\(minutes / 60) u \(minutes % 60) m", comment: "Duur in uren en minuten, kort")
        : L("\(minutes) min", comment: "Duur in minuten, kort")
}
