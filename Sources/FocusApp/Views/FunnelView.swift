import SwiftUI

/// Laat zien welke eerste stappen Outstudy op dit toestel bijhoudt, en laat de gebruiker zelf
/// een anonieme samenvatting delen (bijvoorbeeld met de makers tijdens een test). Er gaat niets
/// automatisch naar internet.
struct FunnelView: View {
    @EnvironmentObject private var store: AppStore

    private var log: FunnelLog { store.funnel }

    var body: some View {
        List {
            Section {
                Text("Outstudy houdt op deze iPhone bij of en wanneer je de eerste stappen zet, zoals je eerste afgeronde blok. Zonder taken, vakken, apps of namen. Er gaat niets naar internet, tenzij je hieronder zelf iets deelt.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Section("Eerste stappen") {
                ForEach(FunnelLog.Step.allCases, id: \.self) { step in
                    LabeledContent {
                        if let minutes = log.minutesAfterStart(step) {
                            Text(minutes == 0 ? L("direct") : L("na \(formatMinutes(minutes))"))
                                .monospacedDigit()
                        } else {
                            Text("nog niet")
                        }
                    } label: {
                        Label(title(step), systemImage: log.has(step) ? "checkmark.circle" : "circle")
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            Section("Tellers") {
                LabeledContent(L("Blokken gestart"), value: "\(log.blocksStarted)")
                LabeledContent(L("Blokken afgerond"), value: "\(log.blocksCompleted)")
                if let median = log.medianStartSeconds {
                    LabeledContent(L("Tijd tot start (mediaan)"), value: L("\(median) s", comment: "Seconden, kort"))
                }
                LabeledContent(L("Teruggekomen op dag 1"), value: log.activeDays.contains(1) ? L("ja") : L("nee"))
                LabeledContent(L("Teruggekomen op dag 7"), value: log.activeDays.contains(7) ? L("ja") : L("nee"))
            }

            Section {
                if let json = try? log.summaryJSON(), let text = String(data: json, encoding: .utf8) {
                    ShareLink(item: text) {
                        Label("Deel anonieme samenvatting", systemImage: "square.and.arrow.up")
                    }
                }
            } footer: {
                Text("De samenvatting bevat alleen deze stappen en tellers, in minuten na de eerste keer openen. Geen datums, geen inhoud en geen toestel-ID. Jij kiest met wie je het deelt.")
            }
        }
        .navigationTitle(L("Eerste stappen"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func title(_ step: FunnelLog.Step) -> String {
        switch step {
        case .firstOpen: return L("App voor het eerst geopend")
        case .questionsAnswered: return L("Vragen beantwoord")
        case .screenTimeGranted: return L("Schermtijd-toestemming gegeven")
        case .appsChosen: return L("Apps gekozen")
        case .onboardingFinished: return L("Introductie afgerond")
        case .firstBlockStarted: return L("Eerste blok gestart")
        case .firstBlockCompleted: return L("Eerste blok afgerond")
        case .nextBlockPlanned: return L("Volgend blok gepland")
        case .thirdBlockCompleted: return L("Drie blokken afgerond")
        case .paywallShown: return L("Plus-aanbod bekeken")
        case .screenTimeDenied: return L("Schermtijd geweigerd")
        case .trialStarted: return L("Proefperiode gestart")
        case .purchased: return L("Plus gekocht")
        }
    }
}
