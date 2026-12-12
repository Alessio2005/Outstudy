import XCTest
@testable import Focus

/// Tests voor de groeiwijzigingen: lokale meting van Plus en Schermtijd, de herinnering voor het einde
/// van de proef, de openbare links en het privacymanifest.
///
/// Kopen, proefperiodes en de respijtperiode zelf zijn in CI niet te testen (geen StoreKit-sessie op de
/// runners, zie docs/plus.md); daarom staan hier alleen de beslissingen die los van StoreKit kunnen.
final class FunnelPlusEventsTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func startedLog() -> FunnelLog {
        var log = FunnelLog()
        log.begin(at: start, existingUser: false)
        return log
    }

    func testPaywallShownCountsPerMomentAndVariantAndMarksTheFirstTime() {
        var log = startedLog()
        log.paywallShown(moment: "addExam", variant: "a", at: start.addingTimeInterval(600))
        log.paywallShown(moment: "addExam", variant: "a", at: start.addingTimeInterval(1200))
        log.paywallShown(moment: "settings", variant: "b", at: start.addingTimeInterval(1800))
        XCTAssertEqual(log.count("paywallShown.addExam.a"), 2)
        XCTAssertEqual(log.count("paywallShown.settings.b"), 1)
        XCTAssertEqual(log.count("paywallShown.weeklyOverview.a"), 0)
        XCTAssertEqual(log.minutesAfterStart(.paywallShown), 10, "Alleen de eerste keer telt als stap")
    }

    func testTrialStartAndPaidPurchaseAreSeparateSteps() {
        var trial = startedLog()
        trial.purchaseTapped(plan: "yearly", variant: "a")
        trial.purchaseFinished(.trialStarted, at: start.addingTimeInterval(120))
        XCTAssertTrue(trial.has(.trialStarted))
        XCTAssertFalse(trial.has(.purchased))
        XCTAssertEqual(trial.count("purchaseTapped.yearly.a"), 1)
        XCTAssertEqual(trial.count("purchaseResult.trialStarted"), 1)

        var paid = startedLog()
        paid.purchaseFinished(.purchased, at: start.addingTimeInterval(120))
        XCTAssertTrue(paid.has(.purchased))
        XCTAssertFalse(paid.has(.trialStarted))
    }

    func testFailedOrCancelledPurchasesOnlyCount() {
        var log = startedLog()
        for outcome in [FunnelLog.PurchaseOutcome.cancelled, .pending, .unverified, .failed] {
            log.purchaseFinished(outcome)
        }
        XCTAssertFalse(log.has(.trialStarted))
        XCTAssertFalse(log.has(.purchased))
        for outcome in ["cancelled", "pending", "unverified", "failed"] {
            XCTAssertEqual(log.count("purchaseResult.\(outcome)"), 1, outcome)
        }
    }

    func testRestoreOutcomesAndPriceLoadFailuresCount() {
        var log = startedLog()
        log.restoreFinished(.nothingFound)
        log.restoreFinished(.nothingFound)
        log.restoreFinished(.restored)
        log.pricesFailedToLoad()
        XCTAssertEqual(log.count("restoreResult.nothingFound"), 2)
        XCTAssertEqual(log.count("restoreResult.restored"), 1)
        XCTAssertEqual(log.count("pricesLoadFailed"), 1)
    }

    func testScreenTimeDeniedIsStepAndCounter() {
        var log = startedLog()
        log.screenTimeDenied(at: start.addingTimeInterval(180))
        log.screenTimeDenied(at: start.addingTimeInterval(900))
        XCTAssertEqual(log.minutesAfterStart(.screenTimeDenied), 3)
        XCTAssertEqual(log.count("screenTimeDenied"), 2)
    }

    func testFurthestOnboardingSlideOnlyGoesUp() {
        var log = startedLog()
        log.reachedOnboardingSlide(3)
        log.reachedOnboardingSlide(1)
        log.reachedOnboardingSlide(7)
        log.reachedOnboardingSlide(5)
        XCTAssertEqual(log.furthestOnboardingSlide, 7)
    }

    func testNumberOfCountersIsBounded() {
        var log = startedLog()
        for i in 0..<(FunnelLog.maxCounters + 40) { log.increment("x.\(i)") }
        XCTAssertEqual(log.counts?.count, FunnelLog.maxCounters)
        log.increment("x.0")
        XCTAssertEqual(log.count("x.0"), 2, "Een bestaande teller blijft doortellen")
        XCTAssertEqual(log.count("x.\(FunnelLog.maxCounters + 1)"), 0)
    }

    /// Een `funnel.json` van vóór deze wijziging bevat de nieuwe velden niet en moet gewoon laden.
    func testFunnelFileFromBeforeThisChangeStillLoads() throws {
        let legacy = """
        {"existingUser":false,"steps":{},"activeDays":[0,1],"blocksStarted":2,"blocksCompleted":1,"startDurations":[8]}
        """
        let log = try JSONDecoder().decode(FunnelLog.self, from: Data(legacy.utf8))
        XCTAssertEqual(log.blocksStarted, 2)
        XCTAssertEqual(log.activeDays, [0, 1])
        XCTAssertNil(log.counts)
        XCTAssertNil(log.furthestOnboardingSlide)
        XCTAssertEqual(log.count("purchaseResult.purchased"), 0)
    }

    func testNewFieldsSurviveARoundTrip() throws {
        var log = startedLog()
        log.paywallShown(moment: "settings", variant: "a", at: start)
        log.reachedOnboardingSlide(4)
        let decoded = try JSONDecoder().decode(FunnelLog.self, from: JSONEncoder().encode(log))
        XCTAssertEqual(decoded, log)
    }

    /// De samenvatting krijgt schema 2 met de tellers, maar nog steeds geen datums of inhoud.
    func testSummarySchemaTwoHasCountersButNoDatesOrContent() throws {
        var log = startedLog()
        log.paywallShown(moment: "addExam", variant: "a", at: start.addingTimeInterval(60))
        log.purchaseFinished(.cancelled)
        log.screenTimeDenied(at: start.addingTimeInterval(120))
        log.reachedOnboardingSlide(11)
        let text = String(data: try log.summaryJSON(), encoding: .utf8) ?? ""
        XCTAssertTrue(text.contains("\"schema\" : 2"))
        XCTAssertTrue(text.contains("\"paywallShown.addExam.a\" : 1"))
        XCTAssertTrue(text.contains("\"purchaseResult.cancelled\" : 1"))
        XCTAssertTrue(text.contains("\"furthestOnboardingSlide\" : 11"))
        XCTAssertTrue(text.contains("\"paywallShown\" : 1"), "Eerste keer in minuten na openen")
        XCTAssertFalse(text.contains("startedAt"))
        XCTAssertFalse(text.contains("1800000000"))
        XCTAssertFalse(text.contains("2027"))
    }
}

final class TrialReminderTests: XCTestCase {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        return c
    }

    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private var trialEnd: Date { now.addingTimeInterval(14 * 86_400) }

    private func plan(end: Date? = nil, willAutoRenew: Bool = true, renewalKnown: Bool = true,
                      priceKnown: Bool = true) -> TrialReminder.Plan {
        TrialReminder.plan(trialEnd: end ?? trialEnd, willAutoRenew: willAutoRenew,
                           renewalKnown: renewalKnown, priceKnown: priceKnown, now: now, daysBefore: 2, calendar: calendar)
    }

    func testSchedulesTwoDaysBeforeTheFirstCharge() {
        let expected = calendar.date(byAdding: .day, value: -2, to: trialEnd)!
        XCTAssertEqual(plan(), .schedule(fireDate: expected))
    }

    /// De fout uit de audit: producten laden niet, dus de bestaande herinnering mag niet verdwijnen.
    func testKeepsTheExistingReminderWhenTheProductDidNotLoad() {
        XCTAssertEqual(plan(priceKnown: false), .keepExisting)
    }

    func testKeepsTheExistingReminderWhenTheRenewalStatusIsUnknown() {
        XCTAssertEqual(plan(willAutoRenew: true, renewalKnown: false), .keepExisting)
    }

    func testCancelsWhenThereIsNoTrial() {
        XCTAssertEqual(TrialReminder.plan(trialEnd: nil, willAutoRenew: true, renewalKnown: true, priceKnown: true,
                                          now: now, daysBefore: 2, calendar: calendar), .cancel)
        XCTAssertEqual(TrialReminder.plan(trialEnd: nil, willAutoRenew: true, renewalKnown: false, priceKnown: false,
                                          now: now, daysBefore: 2, calendar: calendar), .cancel)
    }

    func testCancelsWhenTheUserTurnedOffRenewal() {
        XCTAssertEqual(plan(willAutoRenew: false), .cancel)
        // Ook als het product niet laadde: opgezegd is opgezegd, zolang de status bekend is.
        XCTAssertEqual(plan(willAutoRenew: false, priceKnown: false), .cancel)
    }

    func testCancelsWhenTheReminderMomentHasPassed() {
        let soon = now.addingTimeInterval(86_400)
        XCTAssertEqual(plan(end: soon), .cancel)
        XCTAssertEqual(plan(end: soon, priceKnown: false), .cancel)
    }

    func testReminderDaysComeFromTheConfiguration() {
        XCTAssertEqual(PlusConfig.trialReminderDaysBefore, 2)
        let fromConfig = TrialReminder.plan(trialEnd: trialEnd, willAutoRenew: true, renewalKnown: true,
                                            priceKnown: true, now: now, calendar: calendar)
        XCTAssertEqual(fromConfig, plan())
    }
}

final class PublicLinksTests: XCTestCase {
    private static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // FocusTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // repo

    private func read(_ path: String) throws -> String {
        try String(contentsOf: Self.repoRoot.appendingPathComponent(path), encoding: .utf8)
    }

    func testLinksUseTheRepositoryNameAndHttps() {
        for url in [AppLinks.privacyPolicy, AppLinks.support, AppLinks.terms] {
            XCTAssertEqual(url.scheme, "https")
            XCTAssertEqual(url.host, "alessio2005.github.io")
            XCTAssertTrue(url.path.hasPrefix("/Outstudy/"), "\(url) hoort onder /Outstudy/")
            XCTAssertFalse(url.absoluteString.contains("focus-ios"))
        }
        XCTAssertEqual(AppLinks.privacyPolicy.lastPathComponent, "privacy")
        XCTAssertEqual(AppLinks.support.lastPathComponent, "support")
        XCTAssertEqual(AppLinks.terms.lastPathComponent, "voorwaarden")
    }

    func testEveryLinkPointsToAPageInDocs() throws {
        for (url, file) in [(AppLinks.privacyPolicy, "privacy.md"), (AppLinks.support, "support.md"), (AppLinks.terms, "voorwaarden.md")] {
            XCTAssertTrue(FileManager.default.fileExists(atPath: Self.repoRoot.appendingPathComponent("docs/\(file)").path),
                          "\(url) heeft geen pagina docs/\(file)")
        }
    }

    func testDocsDoNotPointToTheOldPagesAddress() throws {
        for path in ["README.md", "docs/plus.md", "docs/app-store-compliance.md", "docs/app-store-metadata.md",
                     "docs/app-store-privacy.md", "docs/privacy/app-privacy-labels.md"] {
            XCTAssertFalse(try read(path).contains("github.io/focus-ios"), "\(path) noemt nog het oude adres")
        }
    }
}

final class PrivacyManifestTests: XCTestCase {
    private static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()

    private func manifest(_ path: String) throws -> [String: Any] {
        let data = try Data(contentsOf: Self.repoRoot.appendingPathComponent(path))
        return try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
    }

    private func collectedTypes(_ manifest: [String: Any]) -> Set<String> {
        let items = manifest["NSPrivacyCollectedDataTypes"] as? [[String: Any]] ?? []
        return Set(items.compactMap { $0["NSPrivacyCollectedDataType"] as? String })
    }

    /// Moet gelijk blijven aan de App Privacy-labels (docs/privacy/app-privacy-labels.md, tabel 1).
    func testAppManifestListsTheServerDataAndNoTracking() throws {
        let app = try manifest("Sources/FocusApp/PrivacyInfo.xcprivacy")
        XCTAssertEqual(app["NSPrivacyTracking"] as? Bool, false)
        XCTAssertEqual((app["NSPrivacyTrackingDomains"] as? [Any])?.count, 0)
        XCTAssertEqual(collectedTypes(app), [
            "NSPrivacyCollectedDataTypeUserID",
            "NSPrivacyCollectedDataTypeContacts",
            "NSPrivacyCollectedDataTypeProductInteraction",
            "NSPrivacyCollectedDataTypeOtherUserContent",
        ])
        let items = app["NSPrivacyCollectedDataTypes"] as? [[String: Any]] ?? []
        for item in items {
            XCTAssertEqual(item["NSPrivacyCollectedDataTypeTracking"] as? Bool, false)
            XCTAssertEqual(item["NSPrivacyCollectedDataTypeLinked"] as? Bool, true)
            XCTAssertEqual(item["NSPrivacyCollectedDataTypePurposes"] as? [String],
                           ["NSPrivacyCollectedDataTypePurposeAppFunctionality"])
        }
    }

    func testExtensionsKeepTheEmptySharedManifestWithTheUserDefaultsReasons() throws {
        let shared = try manifest("Sources/Shared/PrivacyInfo.xcprivacy")
        XCTAssertEqual(shared["NSPrivacyTracking"] as? Bool, false)
        XCTAssertTrue(collectedTypes(shared).isEmpty, "De extensies verzamelen niets")
        for path in ["Sources/FocusApp/PrivacyInfo.xcprivacy", "Sources/Shared/PrivacyInfo.xcprivacy"] {
            let api = try manifest(path)["NSPrivacyAccessedAPITypes"] as? [[String: Any]] ?? []
            let reasons = api.flatMap { $0["NSPrivacyAccessedAPITypeReasons"] as? [String] ?? [] }
            XCTAssertTrue(reasons.contains("1C8F.1"), "\(path): reden 1C8F.1 ontbreekt")
            XCTAssertTrue(reasons.contains("CA92.1"), "\(path): reden CA92.1 ontbreekt")
        }
    }

    /// Twee bestanden met dezelfde naam in één bundel geeft een buildfout.
    func testTheAppTargetDoesNotAlsoBundleTheSharedManifest() throws {
        let yml = try String(contentsOf: Self.repoRoot.appendingPathComponent("project.yml"), encoding: .utf8)
        let appTarget = try XCTUnwrap(yml.components(separatedBy: "\n  OutstudyWidget:").first)
        XCTAssertTrue(appTarget.contains("- path: Sources/Shared"))
        XCTAssertTrue(appTarget.contains("- PrivacyInfo.xcprivacy"), "De app-target moet het gedeelde manifest uitsluiten")
    }
}
