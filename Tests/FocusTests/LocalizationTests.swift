import XCTest
@testable import Focus

/// Controles op de vertalingen in Sources/Shared/Localizable.xcstrings.
///
/// - elke tekst is in elke taal vertaald (geen ontbrekende keys)
/// - plaatshouders zoals %lld en %@ zijn in elke vertaling gelijk (anders crasht of verspringt tekst)
/// - geen hardcoded zichtbare teksten in de code die buiten de catalogus om gaan
/// - korte labels (tabbladen, knoppen) blijven ook in lange talen kort genoeg
/// - de taalkeuze in de app werkt, ook voor teksten buiten SwiftUI (meldingen, blokkeerscherm)
final class LocalizationTests: XCTestCase {
    private static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // FocusTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // repo

    private static let catalogURL = repoRoot.appendingPathComponent("Sources/Shared/Localizable.xcstrings")

    private struct Entry {
        let key: String
        let shouldTranslate: Bool
        /// Per taal alle varianten (gewone tekst en meervoudsvormen) met hun status.
        let values: [String: [(value: String, state: String)]]
    }

    private static func loadCatalog() throws -> (source: String, entries: [Entry]) {
        let data = try Data(contentsOf: catalogURL)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let source = json["sourceLanguage"] as? String ?? "nl"
        let strings = json["strings"] as? [String: [String: Any]] ?? [:]
        var entries: [Entry] = []
        for (key, body) in strings {
            var values: [String: [(String, String)]] = [:]
            let localizations = body["localizations"] as? [String: Any] ?? [:]
            for (language, raw) in localizations {
                values[language] = collect(raw)
            }
            entries.append(Entry(key: key, shouldTranslate: body["shouldTranslate"] as? Bool ?? true, values: values))
        }
        return (source, entries.sorted { $0.key < $1.key })
    }

    /// Zoekt recursief alle stringUnit's (ook in variations > plural > one/other).
    private static func collect(_ node: Any) -> [(String, String)] {
        guard let dict = node as? [String: Any] else { return [] }
        if let unit = dict["stringUnit"] as? [String: Any] {
            return [(unit["value"] as? String ?? "", unit["state"] as? String ?? "")]
        }
        return dict.values.flatMap { collect($0) }
    }

    private static func placeholders(_ text: String) -> [String] {
        let pattern = try! NSRegularExpression(pattern: #"%(?:\d+\$)?(?:lld|ld|d|@|lf|f|u|llu)"#)
        let range = NSRange(text.startIndex..., in: text)
        return pattern.matches(in: text, range: range).map {
            var spec = String(text[Range($0.range, in: text)!])
            // %1$lld en %lld tellen als hetzelfde type.
            if let dollar = spec.firstIndex(of: "$") { spec = "%" + spec[spec.index(after: dollar)...] }
            return spec
        }.sorted()
    }

    // MARK: Catalogus

    func testCatalogIsNotEmpty() throws {
        let catalog = try Self.loadCatalog()
        XCTAssertEqual(catalog.source, "nl")
        XCTAssertGreaterThan(catalog.entries.count, 300, "De catalogus lijkt leeg; draai de l10n-sync in CI")
    }

    func testEveryStringIsTranslatedInEveryLanguage() throws {
        let catalog = try Self.loadCatalog()
        var missing: [String] = []
        for entry in catalog.entries where entry.shouldTranslate {
            for language in AppLanguage.supported where language != catalog.source {
                guard let variants = entry.values[language], !variants.isEmpty else {
                    missing.append("\(language): \(entry.key)")
                    continue
                }
                if variants.contains(where: { $0.state != "translated" || $0.value.isEmpty }) {
                    missing.append("\(language) (niet klaar): \(entry.key)")
                }
            }
        }
        XCTAssertTrue(missing.isEmpty, "Ontbrekende vertalingen (\(missing.count)):\n" + missing.prefix(40).joined(separator: "\n"))
    }

    func testPlaceholdersMatchInEveryLanguage() throws {
        let catalog = try Self.loadCatalog()
        var problems: [String] = []
        for entry in catalog.entries where entry.shouldTranslate {
            let expected = Self.placeholders(entry.key)
            for (language, variants) in entry.values {
                for variant in variants {
                    let found = Self.placeholders(variant.value)
                    // Een meervoudsvorm mag het getal weglaten ("one" → "een minuut"), maar nooit
                    // een ander type of extra plaatshouders gebruiken.
                    let ok = found == expected || (found.count < expected.count && Set(found).isSubset(of: Set(expected)))
                    if !ok { problems.append("\(language): \(entry.key) → \(variant.value)") }
                }
            }
        }
        XCTAssertTrue(problems.isEmpty, "Plaatshouders kloppen niet:\n" + problems.prefix(40).joined(separator: "\n"))
    }

    func testSupportedLanguagesAreBundled() {
        for language in AppLanguage.supported {
            XCTAssertNotNil(AppLanguage.lprojBundle(language), "\(language).lproj ontbreekt in de app")
        }
    }

    // MARK: Taalkeuze

    override func tearDown() {
        AppLanguage.set(nil)
    }

    func testNormalizedLanguageCodes() {
        XCTAssertEqual(AppLanguage.normalized("en-US"), "en")
        XCTAssertEqual(AppLanguage.normalized("nl_NL"), "nl")
        XCTAssertEqual(AppLanguage.normalized("pt-PT"), "pt-BR")
        XCTAssertEqual(AppLanguage.normalized("pt_BR"), "pt-BR")
        XCTAssertEqual(AppLanguage.normalized("de-AT"), "de")
        XCTAssertNil(AppLanguage.normalized("ja"))
    }

    func testInAppChoiceAppliesToNonSwiftUIText() {
        AppLanguage.set("en")
        XCTAssertEqual(AppLanguage.chosen, "en")
        XCTAssertEqual(L("Studieblok klaar"), "Study block done")
        XCTAssertEqual(PrivacyText.shieldLines(task: "", minutesLeft: 5, isPomodoro: false, strict: true, showTask: false),
                       ["5 min until the end."])

        AppLanguage.set("de")
        XCTAssertEqual(L("Studieblok klaar"), "Lernblock geschafft")

        AppLanguage.set("nl")
        XCTAssertEqual(L("Studieblok klaar"), "Studieblok klaar")
        // Teksten met een regelafbreking moeten ook in de brontaal bestaan (anders valt iOS terug op Engels).
        XCTAssertEqual(L("Welkom bij\nOutstudy"), "Welkom bij\nOutstudy")

        AppLanguage.set(nil)
        XCTAssertNil(AppLanguage.chosen)
    }

    func testPluralsFollowTheLanguage() {
        AppLanguage.set("en")
        XCTAssertEqual(L("\(1) keer een geblokkeerde app geprobeerd"), "Tried a blocked app once")
        XCTAssertEqual(L("\(3) keer een geblokkeerde app geprobeerd"), "Tried a blocked app 3 times")
        AppLanguage.set("nl")
        XCTAssertEqual(L("\(1) keer een geblokkeerde app geprobeerd"), "1 keer een geblokkeerde app geprobeerd")
    }

    func testWeekdayNamesComeFromTheChosenLanguage() {
        AppLanguage.set("en")
        XCTAssertEqual(Weekday.monday.shortName, "Mon")
        AppLanguage.set("nl")
        XCTAssertEqual(Weekday.monday.shortName.lowercased().prefix(2), "ma")
    }

    // MARK: Lengte (pseudo-taal-check)

    /// Labels die in een smalle ruimte staan (tabbalk, metrics, knoppen op het blokkeerscherm).
    private static let shortLabels: [(key: String, max: Int)] = [
        ("Vandaag", 12), ("Plannen", 12), ("Voortgang", 12), ("Samen", 12), ("Inzicht", 12), ("Beloningen", 12),
        ("Ranglijst", 12), ("Blokkeren", 12), ("Meer", 12), ("Week %lld", 16), ("dagen", 10), ("Nu", 10),
        ("min vandaag", 16), ("munten", 16), ("weekritme", 16), ("deze week", 16), ("blokken af", 16), ("pogingen", 16),
        ("Terug naar studeren", 28), ("Start studieblok", 28), ("Je zit in een studieblok", 40),
    ]

    func testShortLabelsStayShortInEveryLanguage() throws {
        let catalog = try Self.loadCatalog()
        var tooLong: [String] = []
        for (key, max) in Self.shortLabels {
            let entry = try XCTUnwrap(catalog.entries.first { $0.key == key }, "Key ontbreekt: \(key)")
            for (language, variants) in entry.values {
                for variant in variants where variant.value.count > max {
                    tooLong.append("\(language): \(variant.value) (\(variant.value.count) > \(max))")
                }
            }
        }
        XCTAssertTrue(tooLong.isEmpty, "Te lang voor de beschikbare ruimte:\n" + tooLong.joined(separator: "\n"))
    }

    // MARK: Geen hardcoded teksten

    /// Zoekt in de broncode naar zichtbare teksten die als gewone String doorgegeven worden zonder `L()`.
    /// Teksten direct in `Text("...")`, `Button("...")` enz. vertaalt SwiftUI zelf; die zijn prima.
    func testNoHardcodedUserFacingStrings() throws {
        let sources = Self.repoRoot.appendingPathComponent("Sources")
        let files = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" } ?? []
        XCTAssertFalse(files.isEmpty)

        // Plekken waar een tekst als String naar het scherm, een melding of het blokkeerscherm gaat.
        let risky = try NSRegularExpression(pattern: [
            #"\b(?:title|message|actionTitle|label|text|footer|detail|subtitle):\s*"[^"]*[A-Za-z]{2,}"#,
            #"\b(?:lastError|notice|info|wipeMessage|subtitle|title)\s*=\s*"[^"]*[A-Za-z]{2,}"#,
            #"\.navigationTitle\(\s*"[^"]*[A-Za-z]"#,
            #"PrimaryButtonLabel\(\s*""#,
            #"\.append\(\s*"[^"]*[A-Za-z]{2,}[^"]* [^"]*""#,
            #"return\s+"[^"]*[A-Za-z]{2,}[^"]* [^"]*""#,
            #"content\.(?:title|body)\s*=\s*""#,
        ].joined(separator: "|"))

        var findings: [String] = []
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            for (index, line) in text.components(separatedBy: .newlines).enumerated() {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("//") || trimmed.hasPrefix("///") || line.contains("l10n-ok") { continue }
                let range = NSRange(line.startIndex..., in: line)
                if risky.firstMatch(in: line, range: range) != nil {
                    findings.append("\(file.lastPathComponent):\(index + 1): \(trimmed)")
                }
            }
        }
        XCTAssertTrue(findings.isEmpty, "Tekst zonder L() (zet L(\"...\") eromheen, of // l10n-ok als het geen zichtbare tekst is):\n"
                      + findings.joined(separator: "\n"))
    }
}
