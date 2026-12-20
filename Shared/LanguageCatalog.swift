import Foundation
import Translation

extension String {
    /// The text without spaces or blank lines at the start and end.
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

/// One language the phone can translate English into.
struct TargetLanguage: Identifiable, Hashable {
    enum Readiness {
        case ready          // the language is downloaded and works offline
        case needsDownload  // Apple supports it, but it must be downloaded first
    }

    let id: String                  // for example "es-MX"
    let language: Locale.Language
    let englishName: String         // for example "Spanish (Mexico)"
    let nativeName: String          // for example "español (México)"
    let readiness: Readiness
}

enum LanguageCatalog {
    /// We always translate FROM English.
    static let english = Locale.Language(identifier: "en")

    /// Custom online-backed entry for Moroccan Darija (not supported natively by Apple Translation).
    static let moroccanDarija = TargetLanguage(
        id: "ary",
        language: Locale.Language(identifier: "ary"),
        englishName: "Moroccan Darija",
        nativeName: "الدارجة المغربية",
        readiness: .ready
    )

    /// Builds an identifier such as "es-MX" or "zh-Hans" from the pieces Apple gives us.
    static func identifier(for language: Locale.Language) -> String {
        var parts: [String] = []
        if let code = language.languageCode?.identifier { parts.append(code) }
        if let script = language.script?.identifier { parts.append(script) }
        if let region = language.region?.identifier { parts.append(region) }
        return parts.joined(separator: "-")
    }

    private static func name(of id: String, in locale: Locale) -> String {
        locale.localizedString(forIdentifier: id) ?? id
    }

    /// Asks the iPhone which languages Apple Translation supports, and which are downloaded.
    static func load() async -> [TargetLanguage] {
        let availability = LanguageAvailability()
        let supported = await availability.supportedLanguages

        var found: [TargetLanguage] = []
        var seen = Set<String>()

        for language in supported {
            if language.languageCode?.identifier == "en" { continue }

            let id = identifier(for: language)
            if id.isEmpty || seen.contains(id) { continue }
            seen.insert(id)

            let status = await availability.status(from: english, to: language)
            let readiness: TargetLanguage.Readiness
            switch status {
            case .installed:
                readiness = .ready
            case .supported:
                readiness = .needsDownload
            default:
                continue
            }

            found.append(
                TargetLanguage(
                    id: id,
                    language: language,
                    englishName: name(of: id, in: Locale(identifier: "en")),
                    nativeName: name(of: id, in: Locale(identifier: id)),
                    readiness: readiness
                )
            )
        }

        // Inject Moroccan Darija if Apple didn't already list it.
        if !seen.contains(moroccanDarija.id) {
            found.append(moroccanDarija)
            seen.insert(moroccanDarija.id)
        }

        // If two entries would show the same name, add the code so variants are clearly labeled.
        let duplicateNames = Dictionary(grouping: found, by: { $0.englishName })
            .filter { $0.value.count > 1 }
            .keys
        let labeled = found.map { item -> TargetLanguage in
            guard duplicateNames.contains(item.englishName) else { return item }
            return TargetLanguage(
                id: item.id,
                language: item.language,
                englishName: "\(item.englishName) [\(item.id)]",
                nativeName: item.nativeName,
                readiness: item.readiness
            )
        }

        return labeled.sorted {
            $0.englishName.localizedCaseInsensitiveCompare($1.englishName) == .orderedAscending
        }
    }
}
