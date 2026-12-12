import Foundation

/// Bestandsopslag van Outstudy: JSON-bestanden in de App Group en tijdelijke exports.
///
/// Bescherming: de JSON-bestanden krijgen expliciet de klasse
/// `completeUntilFirstUserAuthentication`. Ze zijn versleuteld zolang de iPhone na een herstart
/// nog niet ontgrendeld is. De strengere klasse `complete` gebruiken we bewust niet: iOS kan de app
/// op de achtergrond voorstarten terwijl het toestel vergrendeld is, en dan zou de app de bestanden
/// niet kunnen lezen en ze met lege gegevens overschrijven.
/// Een export is alleen bedoeld om meteen te delen en krijgt wél klasse `complete`.
///
/// Back-up: de App Group-map gaat mee in de iPhone-back-up van de gebruiker (iCloud of computer),
/// zodat voortgang meegaat naar een nieuwe telefoon. De exportmap staat in de tijdelijke map en
/// gaat niet mee in een back-up.
enum LocalFiles {
    static let exportFileName = "focusblok-export.json"

    /// Map met alle gegevens van de app (zelfde map als `AppStore` gebruikt).
    static var dataFolder: URL {
        let fm = FileManager.default
        let base = fm.containerURL(forSecurityApplicationGroupIdentifier: FocusShared.appGroup)
            ?? fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("FocusBlok", isDirectory: true) // l10n-ok: oude mapnaam blijft
    }

    static var exportFolder: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("FocusBlokExport", isDirectory: true)
    }

    /// Maakt de opslagmap aan en zet de bescherming op de map en alle bestaande bestanden.
    static func prepareFolder(_ folder: URL) throws {
        let fm = FileManager.default
        let protection = [FileAttributeKey.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication]
        try fm.createDirectory(at: folder, withIntermediateDirectories: true, attributes: protection)
        try fm.setAttributes(protection, ofItemAtPath: folder.path)
        for file in try fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
            try fm.setAttributes(protection, ofItemAtPath: file.path)
        }
    }

    static func write(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    /// Schrijft een nieuwe export. Een eerdere export wordt eerst verwijderd.
    static func writeExport(_ data: Data) throws -> URL {
        try removeExports()
        let fm = FileManager.default
        try fm.createDirectory(at: exportFolder, withIntermediateDirectories: true)
        let url = exportFolder.appendingPathComponent(exportFileName)
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }

    /// Export van het online account (vrienden en groepen), zie `SocialStore.exportFile()`. Die wordt na het
    /// delen opgeruimd, maar blijft staan als de app tijdens het delen wordt afgesloten.
    static let accountExportFileName = "Outstudy-account-export.json" // l10n-ok

    /// Verwijdert alle exports, ook die van oudere versies (die stonden los in de tijdelijke map) en een
    /// achtergebleven account-export.
    static func removeExports() throws {
        let fm = FileManager.default
        let legacy = fm.temporaryDirectory.appendingPathComponent(exportFileName)
        let account = fm.temporaryDirectory.appendingPathComponent(accountExportFileName)
        let all = [exportFolder, legacy, account]
        for url in all where fm.fileExists(atPath: url.path) {
            try fm.removeItem(at: url)
        }
        if all.contains(where: { fm.fileExists(atPath: $0.path) }) {
            throw CocoaError(.fileWriteUnknown)
        }
    }

    /// Verwijdert alle bestanden in de map en controleert daarna dat de map echt leeg is.
    /// Geeft de namen terug van bestanden die niet weg konden.
    static func removeAllFiles(in folder: URL) -> [String] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: folder.path) else { return [] }
        guard let files = try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else {
            return [folder.lastPathComponent]
        }
        var failed: [String] = []
        for file in files {
            do {
                try fm.removeItem(at: file)
            } catch {
                failed.append(file.lastPathComponent)
            }
        }
        let left = (try? fm.contentsOfDirectory(atPath: folder.path)) ?? []
        return Array(Set(failed + left)).sorted()
    }
}
