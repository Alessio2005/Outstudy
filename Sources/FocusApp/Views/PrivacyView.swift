import SwiftUI

/// Uitleg in de app over welke gegevens Outstudy bewaart, waar, en hoe je ze exporteert of wist.
/// De volledige privacyverklaring staat in docs/privacy.md in de repository.
struct PrivacyView: View {
    var body: some View {
        ScrollScreen {
            Card(title: L("Kort gezegd")) {
                Text("Outstudy werkt zonder account, zonder advertenties en zonder analytics. Alles wat je invult blijft op deze telefoon. Zonder vriendenaccount stuurt Outstudy niets naar internet, ook niet naar de makers.")
            }

            if SocialConfig.isEnabled {
                Card(title: L("Vrienden (optioneel)")) {
                    Text("Maak je een vriendenaccount, dan bewaart de vriendenserver (Supabase, in de EU) je gebruikersnaam, een versleutelde vorm van je wachtwoord (nooit het wachtwoord zelf) en alleen de totalen die jij deelt: focusminuten per dag van afgeronde blokken, focus-XP (1 per gefocuste minuut) en je streak. Je gewone XP, level en pogingen deelt Outstudy nooit.")
                    Text("Nooit naar de server: welke apps je blokkeert, je schermtijd, taken, vakken, je parkeerlijst en wanneer je precies studeert. Je inloggegevens staan op deze telefoon in de beveiligde Keychain.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Text("Je account en alles op de server verwijder je zelf bij Vrienden > Account > Account verwijderen.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }

            Card(title: L("Apple Health (optioneel)")) {
                Text("Koppel je Apple Health, dan leest Outstudy alleen je slaap en stappen om je energie voor vandaag te tonen. Outstudy bewaart deze gegevens niet, schrijft niets naar Apple Health en stuurt ze nooit naar de vriendenserver, naar vrienden of naar iCloud. Ze tellen nooit mee voor XP of de ranglijst.")
                Text("Uitzetten kan in Meer > Energie. Welke gegevens je deelt, wijzig je in Instellingen > Privacy en beveiliging > Gezondheid > Outstudy.")
                    .font(.footnote).foregroundStyle(.secondary)
            }

            Card(title: L("Wat Outstudy bewaart")) {
                bullet("Je naam voor de begroeting (als je die invult)")
                bullet("Je studieblokken: taak, vak, datum, tijd, duur en of je het blok afrondde")
                bullet("Hoe vaak je tijdens een blok een geblokkeerde app probeerde te openen")
                bullet("Je parkeerlijst")
                bullet("Je antwoorden uit de introductie (wat je afleidt, wanneer je studeert, je weekdoel) en je laatste en volgende geplande blok")
                bullet("Of en wanneer je de eerste stappen zette, zoals je eerste afgeronde blok")
                bullet("Je blokkeerlijsten, vaste studietijden en limieten")
                bullet("XP, doelen, seizoenen, prestaties en weergave-instellingen")
                Text("Welke apps je kiest, ziet Outstudy zelf niet: iOS geeft alleen versleutelde verwijzingen (tokens) door. Je schermtijd per app leest Outstudy niet uit.")
                    .font(.footnote).foregroundStyle(.secondary)
            }

            Card(title: L("Eerste stappen")) {
                Text("Om de app te verbeteren houdt Outstudy alleen op deze iPhone bij of je de eerste stappen zet: vragen beantwoord, apps gekozen, eerste blok gestart en afgerond, volgend blok gepland, en of je op dag 1 en 7 terugkwam. Zonder inhoud. Er gaat niets automatisch naar de makers.")
                NavigationLink {
                    FunnelView()
                } label: {
                    Label("Bekijk en deel zelf", systemImage: "chevron.right")
                        .labelStyle(.titleOnly)
                        .frame(minHeight: Theme.Size.minTapTarget)
                }
            }

            Card(title: L("Waar het staat")) {
                Text("In de beveiligde opslag van Outstudy op deze iPhone, gedeeld met de onderdelen van Outstudy die apps blokkeren (de Schermtijd-extensies). Andere apps kunnen er niet bij. De bestanden zijn versleuteld zolang je iPhone na een herstart nog niet ontgrendeld is.")
            }

            Card(title: L("Back-ups")) {
                Text("Maak je een iPhone-back-up in iCloud of op je computer, dan neemt iOS de gegevens van Outstudy daarin mee, net als bij andere apps. Die back-up valt onder jouw eigen Apple-account; Outstudy en de makers kunnen er niet bij. Je appkeuzes werken na het terugzetten op een nieuwe telefoon niet meer: die kies je daar opnieuw.")
            }

            Card(title: L("Meldingen en blokkeerscherm")) {
                Text("Meldingen kunnen op je vergrendelscherm verschijnen. Daarom staat je taak standaard niet in meldingen en op het blokkeerscherm. Je kunt dat aanzetten in Instellingen > Privacy.")
            }

            Card(title: L("Exporteren")) {
                Text("Via Instellingen > Gegevens maak je een JSON-bestand met je profiel, blokken, taken en parkeerlijst. Jij kiest met wie of waar je het deelt. Het tijdelijke bestand wordt verwijderd zodra je het scherm verlaat, en ook bij het wissen van al je gegevens.")
            }

            Card(title: L("Wissen")) {
                Text("Instellingen > Alle gegevens wissen verwijdert alles: bestanden, vaste studietijden, limieten, lopende blokkades, geplande en getoonde meldingen en exports. Lukt iets niet, dan zie je precies wat er is blijven staan. Verwijder je de app, dan wist iOS alle gegevens van Outstudy ook.")
                Text("Back-ups die je al eerder hebt gemaakt, beheer je zelf in je iCloud- of computerinstellingen.")
                    .font(.footnote).foregroundStyle(.secondary)
            }

            Card(title: L("Toestemmingen")) {
                Text("Schermtijd: nodig om apps te blokkeren. Je kunt dit altijd uitzetten in de iOS-instellingen; een lopend blok telt dan niet meer voor beloningen.")
                Text("Meldingen: voor pauzes en het einde van je blok. Optioneel.")
                Text("Apple Health: alleen lezen (slaap en stappen), voor je energie op Vandaag. Optioneel.")
            }

            Card(title: L("Vragen")) {
                Text("Outstudy is gemaakt door Alessio, Isabelle en Ties als studieproject van Saxion Deventer. Vragen over privacy kun je stellen via de contactgegevens in de privacyverklaring.")
                    .font(.footnote)
                Link(destination: AppLinks.privacyPolicy) {
                    Label("Volledige privacyverklaring", systemImage: "arrow.up.right.square")
                }
                Link(destination: AppLinks.support) {
                    Label("Hulp en contact", systemImage: "arrow.up.right.square")
                }
            }
        }
        .navigationTitle(L("Privacy"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func bullet(_ text: LocalizedStringKey) -> some View {
        Label(text, systemImage: "circle.fill")
            .labelStyle(BulletLabelStyle())
    }
}

private struct BulletLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("•").foregroundStyle(.secondary)
            configuration.title
        }
    }
}
