import SwiftUI

/// Uitleg in de app over welke gegevens Outstudy bewaart, waar, en hoe je ze exporteert of wist.
/// Het scherm is bewust kort: een samenvatting en een lijst met onderwerpen. Elk onderwerp opent
/// het uitgebreide antwoord. De volledige privacytekst staat in de app zelf; er is geen weblink nodig.
struct PrivacyView: View {
    var body: some View {
        ScrollScreen {
            Card(title: L("Kort gezegd")) {
                Text("Alles blijft op deze telefoon, zonder advertenties en zonder analytics.")
                if SocialConfig.isEnabled {
                    Text("Alleen als je zelf een vriendenaccount maakt, deelt Outstudy je gebruikersnaam en je focustotalen met de vriendenserver.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }

            Card(title: L("Kies een onderwerp")) {
                let topics = PrivacyTopic.visible
                VStack(spacing: 0) {
                    ForEach(Array(topics.enumerated()), id: \.element) { index, topic in
                        if index > 0 { Divider() }
                        NavigationLink {
                            PrivacyTopicView(topic: topic)
                        } label: {
                            PrivacyTopicRow(topic: topic)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Card(title: L("Vragen")) {
                Text("Outstudy is gemaakt door Alessio, Isabelle en Ties als studieproject van Saxion Deventer. Vragen over privacy kun je mailen; het adres staat bij Je rechten en contact.")
                    .font(.footnote)
            }
        }
        .navigationTitle(L("Privacy"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// De onderwerpen van het privacyscherm. De titels zijn dezelfde teksten als de oude kaarten.
enum PrivacyTopic: String, CaseIterable, Identifiable {
    case friends, server, health, stored, steps, location, backups, notifications, export, erase, permissions, rights
    var id: String { rawValue }

    /// "Vrienden" staat er alleen als de vriendenserver in deze build aanstaat.
    static var visible: [PrivacyTopic] {
        allCases.filter { ($0 != .friends && $0 != .server) || SocialConfig.isEnabled }
    }

    var title: String {
        switch self {
        case .friends: L("Vrienden (optioneel)")
        case .server: L("Bewaartermijnen op de server")
        case .health: L("Apple Health (optioneel)")
        case .stored: L("Wat Outstudy bewaart")
        case .steps: L("Eerste stappen")
        case .location: L("Waar het staat")
        case .backups: L("Back-ups")
        case .notifications: L("Meldingen en blokkeerscherm")
        case .export: L("Exporteren")
        case .erase: L("Wissen")
        case .permissions: L("Toestemmingen")
        case .rights: L("Je rechten en contact")
        }
    }

    var summary: String {
        switch self {
        case .friends: L("Alleen je totalen, nooit je apps of taken")
        case .server: L("Wat de server bewaart, waar en hoe lang")
        case .health: L("Alleen lezen, niets bewaard")
        case .stored: L("Je blokken, taken en instellingen")
        case .steps: L("Blijft op deze iPhone")
        case .location: L("Beveiligd op deze iPhone")
        case .backups: L("Via je eigen Apple-account")
        case .notifications: L("Je taak staat er standaard niet in")
        case .export: L("Je gegevens als bestand delen")
        case .erase: L("Alles van deze telefoon verwijderen")
        case .permissions: L("Schermtijd, meldingen en Health")
        case .rights: L("Inzien, wijzigen, wissen en vragen")
        }
    }
}

private struct PrivacyTopicRow: View {
    let topic: PrivacyTopic

    var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            VStack(alignment: .leading, spacing: 2) {
                Text(topic.title)
                    .font(.body)
                    .foregroundStyle(.primary)
                Text(topic.summary)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: Theme.Spacing.s)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, minHeight: Theme.Size.minTapTarget, alignment: .leading)
        .padding(.vertical, Theme.Spacing.xs)
        .contentShape(Rectangle())
    }
}

/// Het uitgebreide antwoord bij één onderwerp.
struct PrivacyTopicView: View {
    let topic: PrivacyTopic

    var body: some View {
        ScrollScreen {
            Card(title: topic.title) { content }
        }
        .navigationTitle(topic.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private var content: some View {
        switch topic {
        case .friends:
            Text("Maak je een vriendenaccount, dan bewaart de vriendenserver (Supabase, in de EU) je gebruikersnaam, een versleutelde vorm van je wachtwoord (nooit het wachtwoord zelf) en alleen de totalen die jij deelt: focusminuten per dag van afgeronde blokken, focus-XP (1 per gefocuste minuut) en je streak. Je gewone XP, level en pogingen deelt Outstudy nooit.")
            Text("Nooit naar de server: welke apps je blokkeert, je schermtijd, taken, vakken, je parkeerlijst en wanneer je precies studeert. Je inloggegevens staan op deze telefoon in de beveiligde Keychain.")
                .font(.footnote).foregroundStyle(.secondary)
            Text("Je account en alles op de server verwijder je zelf bij Vrienden > Account > Account verwijderen.")
                .font(.footnote).foregroundStyle(.secondary)

        case .server:
            Text("Voor je vriendenaccount bewaart de server je gebruikersnaam, een onomkeerbare vorm van je wachtwoord, het tijdstip waarop je bevestigde 16 jaar of ouder te zijn met de versie van deze privacytekst die je accepteerde, je tijdzone en je deelinstellingen. Andere gebruikers zien alleen je gebruikersnaam; je vrienden zien ook de totalen die jij deelt. Je account verdwijnt automatisch na 24 maanden zonder gebruik.")
            bullet("Gefocuste minuten per dag: 62 dagen, direct gewist als je delen uitzet")
            bullet("Totalen, focus-XP en streak: tot je delen uitzet of je account verwijdert")
            bullet("Vrienden en geblokkeerde gebruikers: tot je ze weghaalt. Open vriendverzoeken 30 dagen, uitnodigingscodes 7 dagen")
            bullet("Meldingen over misbruik: tot 180 dagen na afhandeling")
            bullet("Inlogsessies met IP-adres en apparaattype: tot je uitlogt, of 180 dagen na het laatste gebruik")
            bullet("Beveiligingslogboek van de inlogdienst: 30 dagen. Serverlogboek: 1 dag")
            Text("De server staat bij Supabase in Frankfurt (EU), onze verwerker. Supabase-bedrijven in Singapore en de Verenigde Staten kunnen voor beheer en ondersteuning bij de gegevens, onder de standaardcontractbepalingen van de Europese Commissie. Alleen Alessio beheert de server en alle verbindingen zijn versleuteld.")
            Text("Grondslag: de overeenkomst om je account te laten werken. Voor beveiliging en het tegengaan van misbruik is dat ons gerechtvaardigd belang. Een filter weigert aanstootgevende gebruikersnamen; meldingen beoordeelt een mens.")
                .font(.footnote).foregroundStyle(.secondary)
            Text("Na het verwijderen van je account kunnen je gegevens nog maximaal 14 dagen in een back-up staan. Een account kan vanaf 16 jaar; ben je jonger, gebruik Outstudy dan zonder account.")
                .font(.footnote).foregroundStyle(.secondary)

        case .health:
            Text("Koppel je Apple Health, dan leest Outstudy alleen je slaap en stappen om je energie voor vandaag te tonen. Outstudy bewaart deze gegevens niet, schrijft niets naar Apple Health en stuurt ze nooit naar de vriendenserver, naar vrienden of naar iCloud. Ze tellen nooit mee voor XP of de ranglijst.")
            Text("Uitzetten kan in Meer > Energie. Welke gegevens je deelt, wijzig je in Instellingen > Privacy en beveiliging > Gezondheid > Outstudy.")
                .font(.footnote).foregroundStyle(.secondary)

        case .stored:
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

        case .steps:
            Text("Om de app te verbeteren houdt Outstudy alleen op deze iPhone bij of je de eerste stappen zet: vragen beantwoord, apps gekozen, eerste blok gestart en afgerond, volgend blok gepland, en of je op dag 1 en 7 terugkwam. Zonder inhoud. Er gaat niets automatisch naar de makers.")
            NavigationLink {
                FunnelView()
            } label: {
                Label("Bekijk en deel zelf", systemImage: "chevron.right")
                    .labelStyle(.titleOnly)
                    .frame(minHeight: Theme.Size.minTapTarget)
            }

        case .location:
            Text("In de beveiligde opslag van Outstudy op deze iPhone, gedeeld met de onderdelen van Outstudy die apps blokkeren (de Schermtijd-extensies). Andere apps kunnen er niet bij. De bestanden zijn versleuteld zolang je iPhone na een herstart nog niet ontgrendeld is.")

        case .backups:
            Text("Maak je een iPhone-back-up in iCloud of op je computer, dan neemt iOS de gegevens van Outstudy daarin mee, net als bij andere apps. Die back-up valt onder jouw eigen Apple-account; Outstudy en de makers kunnen er niet bij. Je appkeuzes werken na het terugzetten op een nieuwe telefoon niet meer: die kies je daar opnieuw.")

        case .notifications:
            Text("Meldingen kunnen op je vergrendelscherm verschijnen. Daarom staat je taak standaard niet in meldingen en op het blokkeerscherm. Je kunt dat aanzetten in Instellingen > Privacy.")

        case .export:
            Text("Via Instellingen > Gegevens maak je een JSON-bestand met je profiel, blokken, taken en parkeerlijst. Jij kiest met wie of waar je het deelt. Het tijdelijke bestand wordt verwijderd zodra je het scherm verlaat, en ook bij het wissen van al je gegevens.")

        case .erase:
            Text("Instellingen > Alle gegevens wissen verwijdert alles: bestanden, vaste studietijden, limieten, lopende blokkades, geplande en getoonde meldingen en exports. Lukt iets niet, dan zie je precies wat er is blijven staan. Verwijder je de app, dan wist iOS alle gegevens van Outstudy ook.")
            Text("Back-ups die je al eerder hebt gemaakt, beheer je zelf in je iCloud- of computerinstellingen.")
                .font(.footnote).foregroundStyle(.secondary)

        case .permissions:
            Text("Schermtijd: nodig om apps te blokkeren. Je kunt dit altijd uitzetten in de iOS-instellingen; een lopend blok telt dan niet meer voor beloningen.")
            Text("Meldingen: voor pauzes en het einde van je blok. Optioneel.")
            Text("Apple Health: alleen lezen (slaap en stappen), voor je energie op Vandaag. Optioneel.")

        case .rights:
            Text("Verantwoordelijk voor de gegevens van vriendenaccounts is Alessio Gulizia, Handelskade 75, Deventer. Gegevens die alleen op je telefoon staan, verwerkt Outstudy niet: daar heb je zelf de controle over.")
            Text("Inzien en meenemen: Instellingen > Gegevens geeft de gegevens op je telefoon. Wissen: Instellingen > Alle gegevens wissen.")
            if SocialConfig.isEnabled {
                Text("Met een vriendenaccount: Vrienden > Account > Download mijn gegevens geeft alles wat de server over je heeft. Je wijzigt je gebruikersnaam in Account (hooguit één keer per 30 dagen) en zet delen per cijfer aan of uit. Account verwijderen wist je account en gegevens direct.")
            }
            Text("Bezwaar maken of verwerking beperken kan door te mailen. We reageren binnen een maand. Zonder e-mailadres in je account kunnen we een vergeten wachtwoord niet herstellen.")
            Link(destination: URL(string: "mailto:582906@student.saxion.nl")!) {
                Label { Text(verbatim: "582906@student.saxion.nl") } icon: { Image(systemName: "envelope") }
                    .frame(minHeight: Theme.Size.minTapTarget)
            }
            Text("Ben je het niet met ons eens? Dan kun je een klacht indienen bij de Autoriteit Persoonsgegevens. Gaat er iets mis met je gegevens met een hoog risico, dan melden we dat binnen 72 uur bij de Autoriteit Persoonsgegevens en laten we het je in de app weten. Verandert er iets belangrijks in deze privacytekst, dan zie je dat in de app voordat het ingaat.")
                .font(.footnote).foregroundStyle(.secondary)

        }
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

/// Opent het privacyscherm in een sheet, voor plekken buiten een navigatiestapel (aanmelden, betaalmuur).
/// Vervangt de oude weblink: alle uitleg staat in de app zelf.
struct PrivacySheetButton<Content: View>: View {
    @State private var shown = false
    private let label: Content

    init(@ViewBuilder label: () -> Content) { self.label = label() }

    var body: some View {
        Button { shown = true } label: { label }
            .sheet(isPresented: $shown) {
                NavigationStack {
                    PrivacyView()
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Klaar") { shown = false }
                            }
                        }
                }
            }
    }
}
