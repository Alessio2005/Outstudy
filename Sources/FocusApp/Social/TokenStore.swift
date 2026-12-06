import Foundation
import Security

/// Wat er van een ingelogde sessie bewaard wordt. Staat alleen in de Keychain, nooit in UserDefaults of bestanden.
struct StoredSession: Codable, Equatable {
    var accessToken: String
    var refreshToken: String
    /// Laatst bekende accountgegevens, zodat het account ook zonder netwerk zichtbaar blijft.
    var me: Me
}

protocol TokenStore: AnyObject {
    func load() -> StoredSession?
    func save(_ session: StoredSession) throws
    func clear()
}

/// Bewaart de sessie in de Keychain van deze iPhone:
/// - alleen leesbaar na de eerste ontgrendeling sinds het opstarten,
/// - niet in iCloud-sleutelhanger en niet in back-ups naar een ander toestel (`ThisDeviceOnly`).
final class KeychainTokenStore: TokenStore {
    private let service: String
    private let account = "session"

    init(service: String = "nl.focusapp.focus.social") {
        self.service = service
    }

    private var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    func load() -> StoredSession? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return try? Self.decoder.decode(StoredSession.self, from: data)
    }

    func save(_ session: StoredSession) throws {
        let data = try Self.encoder.encode(session)
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        var status = SecItemUpdate(baseQuery as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var add = baseQuery
            add.merge(attributes) { $1 }
            status = SecItemAdd(add as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw KeychainError(status: status) }
    }

    func clear() {
        SecItemDelete(baseQuery as CFDictionary)
    }

    /// De Keychain blijft bestaan als je de app verwijdert; UserDefaults niet. Staat het merkteken er niet,
    /// dan is dit de eerste start na (her)installatie en hoort een oude sessie niet meer bij deze installatie.
    /// Zo ben je na verwijderen en opnieuw installeren altijd uitgelogd.
    @discardableResult
    func clearIfFreshInstall(defaults: UserDefaults = .standard) -> Bool {
        let marker = "nl.focusapp.focus.social.installed"
        guard !defaults.bool(forKey: marker) else { return false }
        clear()
        defaults.set(true, forKey: marker)
        return true
    }

    struct KeychainError: LocalizedError {
        var status: OSStatus
        var errorDescription: String? { L("Je inloggegevens konden niet veilig worden bewaard (code \(status)).") }
    }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()
}

/// Voor tests en de demo: bewaart niets buiten het geheugen.
final class InMemoryTokenStore: TokenStore {
    private var session: StoredSession?

    init(_ session: StoredSession? = nil) {
        self.session = session
    }

    func load() -> StoredSession? { session }
    func save(_ session: StoredSession) throws { self.session = session }
    func clear() { session = nil }
}
