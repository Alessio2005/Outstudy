import XCTest
@testable import Focus

/// Houdt README en docs/design.md in de pas met de app, zodat ze niet opnieuw iets beloven wat niet klopt.
final class DocsTests: XCTestCase {
    private static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // FocusTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // repo

    private func read(_ path: String) throws -> String {
        try String(contentsOf: Self.repoRoot.appendingPathComponent(path), encoding: .utf8)
    }

    func testReadmeNoLongerClaimsNoAccountNoServer() throws {
        let readme = try read("README.md")
        XCTAssertFalse(readme.contains("Geen account, geen server"), "De app heeft optionele accounts, vrienden en Samen")
        XCTAssertTrue(readme.contains("Samen"))
        XCTAssertTrue(readme.contains("Supabase"))
    }

    func testReadmeNamesTheFourTabs() throws {
        let readme = try read("README.md")
        for tab in ["Vandaag", "Plannen", "Voortgang", "Samen"] {
            XCTAssertTrue(readme.contains("**\(tab)**"), "README beschrijft tab \(tab) niet")
        }
    }

    func testDesignDocDescribesNavigationAndCopyRules() throws {
        let design = try read("docs/design.md")
        XCTAssertTrue(design.contains("NextStepCard"))
        XCTAssertTrue(design.contains("## Teksten en uitleg"))
        XCTAssertTrue(design.contains("openBlocking"))
    }

    func testNoDocPointsToTheRemovedMoreTab() throws {
        // Het tabblad Meer bestaat niet meer: instellingen zitten onder Profiel.
        for path in ["README.md", "docs/plus.md", "docs/privacy.md", "docs/support.md", "docs/review-notes.md"] {
            let text = try read(path)
            XCTAssertFalse(text.contains("Meer >"), "\(path) noemt nog Meer > …; gebruik Profiel > …")
            XCTAssertFalse(text.contains("More >"), "\(path) noemt nog More > …; gebruik Profile > …")
        }
    }

    // MARK: App Store- en privacydocumentatie (december 2026)

    func testAppStorePrivacyDocMatchesTheAccountBuild() throws {
        let doc = try read("docs/app-store-privacy.md")
        XCTAssertTrue(doc.contains("**Yes**"), "De Release-build heeft accountfuncties: het antwoord is Yes")
        XCTAssertFalse(doc.contains("→ **No, we do not collect data from this app.**"))
        for type in ["User ID", "Contacts", "Product Interaction", "Other User Content"] {
            XCTAssertTrue(doc.contains(type), "App Privacy-type \(type) ontbreekt")
        }
    }

    func testMetadataDocDoesNotDescribeRemovedFeatures() throws {
        let doc = try read("docs/app-store-metadata.md")
        XCTAssertFalse(doc.contains("laat je plant groeien"), "De plant bestaat niet meer")
        XCTAssertFalse(doc.contains("grow your plant"))
        XCTAssertFalse(doc.contains("the app is in Dutch"), "De app heeft acht talen")
        for language in ["Nederlands", "Engels", "Duits", "Frans", "Spaans", "Italiaans", "Portugees", "Turks"] {
            XCTAssertTrue(doc.contains(language), "Metadata noemt \(language) niet")
        }
    }

    func testPlusDocDescribesLocalPaywallMetering() throws {
        let doc = try read("docs/plus.md")
        XCTAssertFalse(doc.contains("Let op: er is nog geen meting in de app"))
        XCTAssertFalse(doc.contains("geen meting van de betaalmuur"), "Sinds de funnel telt de app de betaalmuur lokaal")
        XCTAssertTrue(doc.contains("funnel.json"))
        XCTAssertTrue(doc.contains("meetplan.md"))
    }

    func testPrivacyPolicyCoversGroupsAndSocialSignIn() throws {
        let doc = try read("docs/privacy.md")
        XCTAssertTrue(doc.contains("Studiegroepjes"))
        XCTAssertTrue(doc.contains("Study groups"))
        XCTAssertTrue(doc.contains("Apple of Google"))
    }

    func testEveryAppLinkTargetIsMentionedInTheReleaseChecklist() throws {
        let checklist = try read("docs/release-checklist.md")
        XCTAssertTrue(checklist.contains("AppLinks.swift"))
        for doc in ["README.md", "docs/release-checklist.md", "docs/app-store-screenshots.md", "docs/docs-audit.md"] {
            XCTAssertFalse(try read(doc).isEmpty, "\(doc) ontbreekt")
        }
    }
}
