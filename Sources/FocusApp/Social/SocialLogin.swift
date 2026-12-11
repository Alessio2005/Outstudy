import AuthenticationServices
import CryptoKit
import SwiftUI
import UIKit

// Inloggen met Apple en Google, zonder externe pakketten.
// - Apple: de standaardknop `SignInWithAppleButton` (AuthenticationServices). We vragen geen naam en geen
//   e-mailadres (`requestedScopes = []`).
// - Google: OAuth 2.0 met PKCE in `ASWebAuthenticationSession` (het systeem-browservenster), met alleen de
//   scope `openid`. Geen Google-SDK nodig; de app ontvangt alleen een ID-token.
// In beide gevallen gaat het ID-token naar onze server (Edge Function `social-login`), die het controleert.
// Zo blijft het idee van Outstudy intact: geen e-mailadres, geen naam, alleen een gebruikersnaam.

enum SocialProvider: String, Codable, Equatable {
    case apple, google
}

/// Wat de app van Apple of Google krijgt. `nonce` is de ruwe waarde; de aanbieder zette de SHA-256 ervan in het token.
struct SocialCredential: Equatable {
    var provider: SocialProvider
    var idToken: String
    var nonce: String
    /// Alleen Apple: nodig om bij het verwijderen van het account de toegang in te trekken.
    var authorizationCode: String?
}

/// Gegevens voor een nieuw account via Apple of Google.
struct SocialSignup: Equatable {
    var username: String
    var isAtLeast16: Bool
}

enum SocialLoginError: Error, Equatable, LocalizedError {
    /// De gebruiker sloot het venster. Geen foutmelding tonen.
    case cancelled
    case failed

    var errorDescription: String? {
        switch self {
        case .cancelled: return nil
        case .failed: return L("Inloggen met Apple of Google is niet gelukt. Probeer het opnieuw.")
        }
    }
}

// MARK: Nonce en PKCE

enum SocialNonce {
    /// `length` willekeurige bytes als hex (dus 2 × `length` tekens).
    static func random(length: Int = 32) -> String {
        var bytes = [UInt8](repeating: 0, count: length)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        precondition(status == errSecSuccess, "Geen willekeurige bytes beschikbaar")
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    static func sha256Hex(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

// MARK: Apple

enum AppleSignIn {
    /// Zet het verzoek klaar en geeft de ruwe nonce terug die je bij `credential(from:nonce:)` nodig hebt.
    static func prepare(_ request: ASAuthorizationAppleIDRequest) -> String {
        let nonce = SocialNonce.random()
        request.requestedScopes = [] // geen naam en geen e-mailadres
        request.nonce = SocialNonce.sha256Hex(nonce)
        return nonce
    }

    static func credential(from result: Result<ASAuthorization, Error>, nonce: String) throws -> SocialCredential {
        switch result {
        case let .failure(error):
            if (error as? ASAuthorizationError)?.code == .canceled { throw SocialLoginError.cancelled }
            throw SocialLoginError.failed
        case let .success(authorization):
            guard let apple = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let tokenData = apple.identityToken,
                  let token = String(data: tokenData, encoding: .utf8) else { throw SocialLoginError.failed }
            let code = apple.authorizationCode.flatMap { String(data: $0, encoding: .utf8) }
            return SocialCredential(provider: .apple, idToken: token, nonce: nonce, authorizationCode: code)
        }
    }
}

// MARK: Google

@MainActor
final class GoogleSignIn: NSObject, ASWebAuthenticationPresentationContextProviding {
    private var session: ASWebAuthenticationSession?

    /// Het door Google voorgeschreven schema voor iOS-clients: het client-ID achterstevoren.
    nonisolated static func redirectScheme(for clientID: String) -> String {
        let suffix = ".apps.googleusercontent.com"
        let id = clientID.hasSuffix(suffix) ? String(clientID.dropLast(suffix.count)) : clientID
        return "com.googleusercontent.apps.\(id)"
    }

    nonisolated static func authorizationURL(clientID: String, challenge: String, nonceHash: String, state: String) -> URL {
        var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: "\(redirectScheme(for: clientID)):/oauth2redirect"),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: "openid"), // geen e-mailadres, geen profiel
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "nonce", value: nonceHash),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "prompt", value: "select_account"),
        ]
        return components.url!
    }

    func signIn(clientID: String) async throws -> SocialCredential {
        let verifier = SocialNonce.random(length: 48)
        let challenge = SocialNonce.base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))
        let nonce = SocialNonce.random()
        let state = SocialNonce.random(length: 16)
        let url = Self.authorizationURL(clientID: clientID, challenge: challenge,
                                        nonceHash: SocialNonce.sha256Hex(nonce), state: state)

        let callback = try await authenticate(url: url, scheme: Self.redirectScheme(for: clientID))
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard items.first(where: { $0.name == "state" })?.value == state,
              let code = items.first(where: { $0.name == "code" })?.value else {
            if items.first(where: { $0.name == "error" })?.value == "access_denied" { throw SocialLoginError.cancelled }
            throw SocialLoginError.failed
        }
        let token = try await exchange(code: code, verifier: verifier, clientID: clientID)
        return SocialCredential(provider: .google, idToken: token, nonce: nonce, authorizationCode: nil)
    }

    private func authenticate(url: URL, scheme: String) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: scheme) { callback, error in
                if let callback {
                    continuation.resume(returning: callback)
                } else if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin {
                    continuation.resume(throwing: SocialLoginError.cancelled)
                } else {
                    continuation.resume(throwing: SocialLoginError.failed)
                }
            }
            session.presentationContextProvider = self
            self.session = session
            if !session.start() { continuation.resume(throwing: SocialLoginError.failed) }
        }
    }

    /// Wisselt de code (met PKCE-verifier, zonder client secret) in voor een ID-token.
    private func exchange(code: String, verifier: String, clientID: String) async throws -> String {
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var form = URLComponents()
        form.queryItems = [
            URLQueryItem(name: "code", value: code),
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: "\(Self.redirectScheme(for: clientID)):/oauth2redirect"),
            URLQueryItem(name: "grant_type", value: "authorization_code"),
            URLQueryItem(name: "code_verifier", value: verifier),
        ]
        request.httpBody = form.percentEncodedQuery.map { Data($0.utf8) }
        let session = URLSession(configuration: .ephemeral)
        do {
            let (data, response) = try await session.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let token = json["id_token"] as? String else { throw SocialLoginError.failed }
            return token
        } catch let error as SocialLoginError {
            throw error
        } catch {
            throw SocialLoginError.failed
        }
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        return windows.first(where: \.isKeyWindow) ?? ASPresentationAnchor()
    }
}

// MARK: Knoppen

/// "Doorgaan met Apple" (de standaardknop van Apple) en "Doorgaan met Google" onder elkaar.
/// Geeft het resultaat door; wat er daarna gebeurt (inloggen, aanmelden, verwijderen) beslist de aanroeper.
struct SocialLoginButtons: View {
    enum Intent {
        /// "Doorgaan met …": inloggen of een account maken.
        case `continue`
        /// "Inloggen met …": een bestaand account bevestigen, bijvoorbeeld voor verwijderen.
        case confirm
    }

    var intent: Intent = .continue
    /// Alleen deze aanbieder tonen (bij het bevestigen van een bestaand account); anders alle beschikbare.
    var only: SocialProvider?
    var disabled = false
    var onResult: (Result<SocialCredential, SocialLoginError>) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var appleNonce = ""

    private var showsApple: Bool { only == nil || only == .apple }
    private var googleClientID: String? { only == nil || only == .google ? SocialConfig.googleClientID : nil }

    var body: some View {
        VStack(spacing: Theme.Spacing.m) {
            if showsApple {
                SignInWithAppleButton(intent == .continue ? .continue : .signIn) { request in
                    appleNonce = AppleSignIn.prepare(request)
                } onCompletion: { result in
                    do {
                        onResult(.success(try AppleSignIn.credential(from: result, nonce: appleNonce)))
                    } catch {
                        onResult(.failure(error as? SocialLoginError ?? .failed))
                    }
                }
                .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
                .frame(height: Theme.Size.primaryButtonHeight)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
                .disabled(disabled)
            }
            if let clientID = googleClientID {
                GoogleButton(title: intent == .continue ? "Doorgaan met Google" : "Inloggen met Google") {
                    Task { @MainActor in
                        do {
                            // Een nieuwe sessie per keer; het object blijft in leven zolang het venster open is.
                            onResult(.success(try await GoogleSignIn().signIn(clientID: clientID)))
                        } catch {
                            onResult(.failure(error as? SocialLoginError ?? .failed))
                        }
                    }
                }
                .disabled(disabled)
            }
        }
    }
}

/// Google-knop volgens de merkrichtlijnen: wit (licht) of donker vlak, dun kader, de kleurige G links, zwarte of
/// lichte tekst. De G staat in Assets.xcassets/GoogleG (vector).
struct GoogleButton: View {
    var title: LocalizedStringKey
    var action: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.m) {
                Image("GoogleG")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 20, height: 20)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.body.weight(.medium))
            }
            .foregroundStyle(colorScheme == .dark ? Color(hex: 0xE3E3E3) : Color(hex: 0x1F1F1F))
            .frame(maxWidth: .infinity, minHeight: Theme.Size.primaryButtonHeight)
            .background(colorScheme == .dark ? Color(hex: 0x131314) : Color.white, in: shape)
            .overlay(shape.strokeBorder(colorScheme == .dark ? Color(hex: 0x8E918F) : Color(hex: 0x747775), lineWidth: 1))
            .opacity(isEnabled ? 1 : 0.5)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous) }
}
