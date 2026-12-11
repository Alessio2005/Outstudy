import Foundation

/// Gebruikersnaamfilter in de app: dezelfde regels en lijsten als `private.username_problem` op de server
/// (bron: supabase/filters/usernames.json, uitleg in scripts/username_filter.py). De server beslist;
/// de app geeft alleen meteen feedback zodat iemand niet eerst op "Maak account" hoeft te drukken.
enum UsernameFilter {
    enum Problem: String, Equatable {
        case validationFailed = "validation_failed"
        case notAllowed = "username_not_allowed"
    }

    /// `nil` als de naam mag. Verwacht ruwe invoer; normaliseert zelf (trim + kleine letters).
    static func problem(_ raw: String) -> Problem? {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard matches(format, name), !name.contains("..") else { return .validationFailed }
        if matches(protectedPrefix, name) { return .notAllowed }
        var s = String(name.filter { $0 != "_" && $0 != "." }.map(leet))
        for allow in compiled.allow {
            s = allow.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "#")
        }
        if compiled.whole.contains(where: { matches($0, s) }) { return .notAllowed }
        if compiled.anywhere.contains(where: { $0.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil }) {
            return .notAllowed
        }
        return nil
    }

    /// Voor groepsnamen: bevat dit ene woord een verboden woord? Zonder de lijsten met gereserveerde namen en
    /// impersonatie (zoals `private.clean_group_name` op de server).
    static func containsBlockedWord(_ word: String) -> Bool {
        var s = String(word.lowercased().map(leet))
        for allow in compiled.allow {
            s = allow.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "#")
        }
        return compiled.blockedWhole.contains { matches($0, s) } || compiled.blockedAnywhere.contains { matches($0, s) }
    }

    /// Patroon voor één woord: elke letter mag herhaald worden, i=l, u=v, m=rn, w=vv, l33t-cijfers.
    static func pattern(for word: String) -> String {
        word.map(leet).map { ch -> String in
            switch ch {
            case "m": return "(?:m|rn)+"
            case "w": return "(?:w|vv)+"
            case "i", "l": return "[il]+"
            case "u": return "[uv]+"
            default: return "\(ch)+"
            }
        }.joined()
    }

    // MARK: - Intern

    private static let format = regex("^[a-z0-9][a-z0-9_.]{1,18}[a-z0-9_]$")
    private static let protectedPrefix = regex("^(demo|review)[._]")

    private static func leet(_ ch: Character) -> Character {
        switch ch {
        case "0": return "o"
        case "1": return "i"
        case "3": return "e"
        case "4": return "a"
        case "5": return "s"
        case "7": return "t"
        case "8": return "b"
        case "9": return "g"
        default: return ch
        }
    }

    private struct Compiled {
        let allow: [NSRegularExpression]
        let whole: [NSRegularExpression]
        let anywhere: [NSRegularExpression]
        let blockedWhole: [NSRegularExpression]
        let blockedAnywhere: [NSRegularExpression]
    }

    private static let compiled: Compiled = {
        let d = UsernameFilterData.self
        return Compiled(
            allow: d.allow.map { regex(pattern(for: $0)) },
            whole: (d.reserved + d.exact).map { regex("^" + pattern(for: $0) + "$") },
            anywhere: (d.contains + d.impersonation).map { regex(pattern(for: $0)) },
            blockedWhole: d.exact.map { regex("^" + pattern(for: $0) + "$") },
            blockedAnywhere: d.contains.map { regex(pattern(for: $0)) }
        )
    }()

    private static func regex(_ pattern: String) -> NSRegularExpression {
        // Patronen komen uit eigen, geteste lijsten; een fout hier is een programmeerfout.
        try! NSRegularExpression(pattern: pattern)
    }

    private static func matches(_ re: NSRegularExpression, _ s: String) -> Bool {
        re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil
    }
}
