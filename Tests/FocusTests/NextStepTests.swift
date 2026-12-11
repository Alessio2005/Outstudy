import XCTest
@testable import Focus

/// De "volgende stap" op Vandaag: één zin die zegt wat je nu het beste kunt doen.
final class NextStepTests: XCTestCase {
    /// Een gebruiker die alles op orde heeft en al blokken deed.
    private func input(_ change: (inout NextStep.Input) -> Void = { _ in }) -> NextStep.Input {
        var value = NextStep.Input(screenTimeAuthorized: true, listHasSelection: true, hasFinishedBlock: true,
                                   plannedBlockNow: false, weekGoalReached: false, hasLastBlock: true)
        change(&value)
        return value
    }

    func testMissingPermissionComesFirst() {
        let step = NextStep.resolve(input { $0.screenTimeAuthorized = false; $0.listHasSelection = false; $0.hasFinishedBlock = false })
        XCTAssertEqual(step, .allowBlocking)
        XCTAssertEqual(step.action, .requestPermission)
    }

    func testEmptyListComesBeforeFirstBlock() {
        let step = NextStep.resolve(input { $0.listHasSelection = false; $0.hasFinishedBlock = false })
        XCTAssertEqual(step, .chooseApps)
        XCTAssertEqual(step.action, .openBlocking)
    }

    func testFirstBlockForNewUserHasNoExtraButton() {
        let step = NextStep.resolve(input { $0.hasFinishedBlock = false; $0.hasLastBlock = false })
        XCTAssertEqual(step, .firstBlock)
        XCTAssertNil(step.action, "De zwevende knop Start studieblok is de actie; geen dubbele knop")
    }

    func testRunningPlannedBlockBeatsGoalAndRepeat() {
        XCTAssertEqual(NextStep.resolve(input { $0.plannedBlockNow = true; $0.weekGoalReached = true }), .plannedBlockNow)
    }

    func testReachedGoalIsCalmNotPushy() {
        let step = NextStep.resolve(input { $0.weekGoalReached = true })
        XCTAssertEqual(step, .weekGoalReached)
        XCTAssertNil(step.action)
    }

    func testRepeatLastWhenThereIsOne() {
        let step = NextStep.resolve(input())
        XCTAssertEqual(step, .repeatLast)
        XCTAssertEqual(step.action, .repeatLast)
    }

    func testPlainStartWithoutLastBlock() {
        XCTAssertEqual(NextStep.resolve(input { $0.hasLastBlock = false }), .startBlock)
    }

    func testEveryStepHasAtMostOneAction() {
        let all: [NextStep] = [.allowBlocking, .chooseApps, .firstBlock, .plannedBlockNow, .weekGoalReached, .repeatLast, .startBlock]
        // Alleen stappen die iets vooraf nodig hebben of een voorinvulling bieden krijgen een knop.
        XCTAssertEqual(all.compactMap(\.action).count, 3)
    }
}
