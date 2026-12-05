import XCTest
@testable import Focus

/// Zelfde testset als de server (supabase/filters/username-cases.tsv), zodat app en server niet uit elkaar lopen.
final class UsernameFilterTests: XCTestCase {
    func testSharedCases() {
        XCTAssertGreaterThan(UsernameCases.all.count, 100)
        for (name, expected) in UsernameCases.all {
            let got = UsernameFilter.problem(name)?.rawValue ?? "ok"
            XCTAssertEqual(got, expected, "naam \(name.debugDescription)")
        }
    }

    func testPatternMatchesServer() {
        XCTAssertEqual(UsernameFilter.pattern(for: "admin"), "a+d+(?:m|rn)+[il]+n+")
        XCTAssertEqual(UsernameFilter.pattern(for: "1488"), "[il]+a+b+b+")
        XCTAssertEqual(UsernameFilter.pattern(for: "fuck"), "f+[uv]+c+k+")
    }

    func testNewUsernameUsesFilterButLookupDoesNot() {
        XCTAssertNotNil(SocialValidation.newUsernameProblem("focusblok_support"))
        XCTAssertNil(SocialValidation.usernameProblem("demo_lisa"), "bestaande demo-accounts moeten vindbaar blijven")
        XCTAssertNil(SocialValidation.newUsernameProblem("sam_studeert"))
    }

    func testMockServerRejectsFilteredName() async {
        let api = MockSocialAPI()
        do {
            _ = try await api.register(username: "k4nk3r", password: "een-lang-wachtwoord-123", email: nil, isAtLeast16: true)
            XCTFail("had geweigerd moeten worden")
        } catch let error as SocialError {
            guard case .usernameNotAllowed = error else { return XCTFail("verkeerde fout: \(error)") }
        } catch {
            XCTFail("onverwachte fout: \(error)")
        }
    }
}
