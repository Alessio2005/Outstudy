import Foundation

/// Maximale lengtes van vrije tekst. Houdt opslag, meldingen en het blokkeerscherm overzichtelijk
/// en voorkomt dat extreem lange invoer de app of de extensies vertraagt.
enum InputLimits {
    static let nickname = 30
    static let task = 150
    static let subject = 60
    static let note = 500
    static let listName = 40

    /// Kapt tekst af op het maximum aantal tekens (tekens zoals de gebruiker ze ziet, dus emoji tellen als één).
    static func clamp(_ text: String, to limit: Int) -> String {
        text.count > limit ? String(text.prefix(limit)) : text
    }

    /// Spaties en enters aan begin en eind weg, daarna afkappen.
    static func clean(_ text: String, to limit: Int) -> String {
        clamp(text.trimmingCharacters(in: .whitespacesAndNewlines), to: limit)
    }
}
