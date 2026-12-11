import XCTest
@testable import Focus

/// Tests voor inloggen met Apple en Google: nonce en PKCE, Google-instellingen, het account-model en de
/// aanmeld- en verwijderstroom (met de nepserver). De echte Apple- en Google-vensters en de controle van de
/// ID-tokens (Edge Function `social-login`) vallen hier buiten.
final class SocialLoginHelpersTests: XCTestCase {
    func testSha256HexMatchesKnownVector() {
        XCTAssertEqual(SocialNonce.sha256Hex("abc"), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }

    func testRandomNonceIsHexAndUnique() {
        let a = SocialNonce.random(), b = SocialNonce.random()
        XCTAssertEqual(a.count, 64)
        XCTAssertNotEqual(a, b)
        XCTAssertNotNil(a.range(of: "^[0-9a-f]+$", options: .regularExpression))
    }

    func testBase64URLHasNoPaddingOrUnsafeCharacters() {
        let text = SocialNonce.base64URL(Data([0xfb, 0xff, 0xfe, 0x01]))
        XCTAssertEqual(text, "-__-AQ")
    }

    func testGoogleRedirectSchemeIsReversedClientID() {
        XCTAssertEqual(GoogleSignIn.redirectScheme(for: "1234-abc.apps.googleusercontent.com"),
                       "com.googleusercontent.apps.1234-abc")
    }

    @MainActor
    func testGoogleURLAsksForOpenIDOnlyWithPKCE() throws {
        let url = GoogleSignIn.authorizationURL(clientID: "1234-abc.apps.googleusercontent.com",
                                                challenge: "chal", nonceHash: "hash", state: "st")
        let items = Dictionary(uniqueKeysWithValues: (URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? [])
            .map { ($0.name, $0.value ?? "") })
        XCTAssertEqual(url.host, "accounts.google.com")
        XCTAssertEqual(items["scope"], "openid", "geen e-mailadres of profiel opvragen")
        XCTAssertEqual(items["code_challenge_method"], "S256")
        XCTAssertEqual(items["code_challenge"], "chal")
        XCTAssertEqual(items["nonce"], "hash")
        XCTAssertEqual(items["state"], "st")
        XCTAssertEqual(items["response_type"], "code")
        XCTAssertEqual(items["redirect_uri"], "com.googleusercontent.apps.1234-abc:/oauth2redirect")
    }

    func testGoogleClientIDMustLookLikeAClientID() {
        XCTAssertEqual(SocialConfig.googleClientID(info: ["FocusBlokGoogleClientID": " 1-a.apps.googleusercontent.com "]),
                       "1-a.apps.googleusercontent.com")
        XCTAssertNil(SocialConfig.googleClientID(info: ["FocusBlokGoogleClientID": ""]))
        XCTAssertNil(SocialConfig.googleClientID(info: ["FocusBlokGoogleClientID": "$(FOCUSBLOK_GOOGLE_CLIENT_ID)"]))
        XCTAssertNil(SocialConfig.googleClientID(info: ["FocusBlokGoogleClientID": ".apps.googleusercontent.com"]))
        XCTAssertNil(SocialConfig.googleClientID(info: [:]))
    }

    func testMeWithoutSignInMethodIsAPasswordAccount() throws {
        let json = #"{"id":"9F5B7A68-6C57-4C5B-9E0D-1C3A2B4D5E6F","username":"sam","createdAt":0,"sharing":{"focusMinutes":false,"xp":false,"streak":false}}"#
        let me = try JSONDecoder().decode(Me.self, from: Data(json.utf8))
        XCTAssertNil(me.signInMethod)
        XCTAssertTrue(me.hasPassword)
    }

    func testAppleAndGoogleAccountsHaveNoPassword() {
        var me = Me(id: UUID(), username: "sam", createdAt: Date(), sharing: SharingSettings())
        me.signInMethod = .apple
        XCTAssertFalse(me.hasPassword)
        me.signInMethod = .google
        XCTAssertFalse(me.hasPassword)
        me.signInMethod = .password
        XCTAssertTrue(me.hasPassword)
    }

    func testServerCodesMapToSocialErrors() {
        XCTAssertEqual(SocialError.from(status: 404, code: "signup_required", message: nil, field: nil, retryAfter: nil), .signupRequired)
        XCTAssertEqual(SocialError.from(status: 503, code: "social_login_unavailable", message: nil, field: nil, retryAfter: nil),
                       .socialLoginUnavailable)
    }
}

@MainActor
final class SocialLoginStoreTests: XCTestCase {
    private lazy var api = MockSocialAPI()
    private lazy var social = SocialStore(api: api, mode: .demo)

    private func apple(_ id: String = "apple-user-1") -> SocialCredential {
        SocialCredential(provider: .apple, idToken: id, nonce: "nonce", authorizationCode: "code")
    }

    func testUnknownAppleAccountNeedsASignupFirst() async throws {
        do {
            try await social.socialLogin(apple())
            XCTFail("verwacht signupRequired")
        } catch {
            XCTAssertEqual(error as? SocialError, .signupRequired)
        }
        XCTAssertFalse(social.isSignedIn)
        XCTAssertTrue(api.accounts.isEmpty)
    }

    func testSignupCreatesAccountWithoutPasswordAndSharesNothing() async throws {
        try await social.socialLogin(apple(), signup: SocialSignup(username: "Noor_S", isAtLeast16: true))
        XCTAssertTrue(social.isSignedIn)
        XCTAssertEqual(social.me?.username, "noor_s")
        XCTAssertEqual(social.me?.signInMethod, .apple)
        XCTAssertEqual(social.me?.hasPassword, false)
        XCTAssertFalse(social.sharing.sharesAnything)
    }

    func testSignupRequiresSixteen() async throws {
        do {
            try await social.socialLogin(apple(), signup: SocialSignup(username: "jong", isAtLeast16: false))
            XCTFail("verwacht ageRequirement")
        } catch {
            XCTAssertEqual(error as? SocialError, .ageRequirement)
        }
        XCTAssertFalse(social.isSignedIn)
    }

    func testSecondLoginFindsTheSameAccount() async throws {
        try await social.socialLogin(apple(), signup: SocialSignup(username: "noor_s", isAtLeast16: true))
        let id = social.me?.id
        await social.logout()
        XCTAssertFalse(social.isSignedIn)
        try await social.socialLogin(apple())
        XCTAssertEqual(social.me?.id, id)
        XCTAssertEqual(api.accounts.count, 1)
    }

    func testGoogleAndAppleAreSeparateAccounts() async throws {
        try await social.socialLogin(apple("same"), signup: SocialSignup(username: "noor_a", isAtLeast16: true))
        await social.logout()
        let google = SocialCredential(provider: .google, idToken: "same", nonce: "nonce", authorizationCode: nil)
        do {
            try await social.socialLogin(google)
            XCTFail("verwacht signupRequired")
        } catch {
            XCTAssertEqual(error as? SocialError, .signupRequired)
        }
    }

    func testTakenUsernameIsRejected() async throws {
        api.addUser(username: "noor_s")
        do {
            try await social.socialLogin(apple(), signup: SocialSignup(username: "noor_s", isAtLeast16: true))
            XCTFail("verwacht usernameTaken")
        } catch {
            XCTAssertEqual(error as? SocialError, .usernameTaken)
        }
    }

    func testSocialAccountCannotBeDeletedWithAPasswordOnlyWithTheSameLogin() async throws {
        try await social.socialLogin(apple(), signup: SocialSignup(username: "noor_s", isAtLeast16: true))
        let id = try XCTUnwrap(social.me?.id)

        do {
            try await social.deleteAccount(password: "")
            XCTFail("zonder wachtwoord kan dit niet")
        } catch {
            XCTAssertEqual(error as? SocialError, .invalidCredentials)
        }
        do {
            try await social.deleteAccount(confirmedWith: apple("andere-gebruiker"))
            XCTFail("een andere Apple-login hoort te falen")
        } catch {
            XCTAssertEqual(error as? SocialLoginError, .failed)
        }
        XCTAssertTrue(social.isSignedIn)

        try await social.deleteAccount(confirmedWith: apple())
        XCTAssertFalse(social.isSignedIn)
        XCTAssertNil(api.accounts[id])
    }
}
