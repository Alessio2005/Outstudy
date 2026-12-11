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
}
