import SwiftUI

/// Welkomstscherm in de stijl van Apple's eigen apps: een titel, een korte lijst functies met
/// SF Symbols en één knop onderaan. Daarna één stap voor Schermtijd-toestemming.
struct OnboardingView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var screenTime: ScreenTimeManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var iconSize: CGFloat = 56
    @State private var step = 0

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                Group {
                    if step == 0 { welcome } else { permission }
                }
                .padding(.horizontal, Theme.Spacing.xxl)
                .padding(.top, Theme.Spacing.xxl * 2)
                .padding(.bottom, Theme.Spacing.xl)
                .frame(maxWidth: 540)
                .frame(maxWidth: .infinity)
            }

            VStack(spacing: Theme.Spacing.m) {
                Button {
                    if step == 0 {
                        withAnimation(Theme.Motion.animation(reduceMotion: reduceMotion)) { step = 1 }
                    } else {
                        AppStore.requestNotificationPermission()
                        store.updateProfile { $0.onboardingDone = true }
                    }
                } label: {
                    PrimaryButtonLabel(step == 0 ? L("Ga door") : L("Aan de slag"))
                }
                .primaryButtonStyle()

                if step == 1 && !screenTime.isAuthorized {
                    Text("Je kunt dit ook later doen in Instellingen.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.bottom, Theme.Spacing.l)
            .frame(maxWidth: 540)
        }
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxl) {
            Text("Welkom bij\nOutstudy")
                .font(.largeTitle.bold())
                .frame(maxWidth: .infinity, alignment: .center)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                FeatureRow(systemImage: "checklist", title: L("Eén blok, één taak"),
                           text: L("Plan een telefoonvrij studieblok met één concrete taak. Vrij of met Pomodoro-rondes."))
                FeatureRow(systemImage: "lock", title: L("Afleiding op slot"),
                           text: L("De apps die jou afleiden gaan op slot. Bellen en berichten blijven werken."))
                FeatureRow(systemImage: "tray", title: L("Parkeer je gedachten"),
                           text: L("Schiet je iets te binnen? Zet het op je parkeerlijst en ga door."))
                FeatureRow(systemImage: "trophy", title: L("Strijd om de top"),
                           text: L("Verdien XP, studeer in je eigen weekritme en vul je seizoen. Een gemiste dag kost niets."))
            }
        }
    }

    private var permission: some View {
        VStack(spacing: Theme.Spacing.l) {
            Image(systemName: "hourglass")
                .font(.system(size: iconSize, weight: .regular))
                .foregroundStyle(.tint)
                .padding(.bottom, Theme.Spacing.s)
                .accessibilityHidden(true)
            Text("Schermtijd")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            Text("Outstudy gebruikt Schermtijd van iOS om apps te blokkeren. Je kiest zelf welke apps. Alles blijft op je iPhone.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Group {
                if screenTime.isAuthorized {
                    Label("Toestemming gegeven", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Theme.Colors.positive)
                        .font(.headline)
                } else {
                    Button("Geef toegang") {
                        Task { await screenTime.requestAuthorization() }
                    }
                    .secondaryButtonStyle()
                }
            }
            .padding(.top, Theme.Spacing.s)

            if let error = screenTime.lastError {
                Text(error).font(.footnote).foregroundStyle(Theme.Colors.critical).multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
