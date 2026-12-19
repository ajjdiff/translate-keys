import Foundation
import Translation

/// Every way a translation can fail, each with a message that says what to do next.
enum TranslationFailure: Error {
    case emptyText
    case notDownloaded(String)
    case unsupported
    case failed(String)

    var message: String {
        switch self {
        case .emptyText:
            return "There's no text to translate yet."
        case .notDownloaded(let name):
            return "\(name) isn't downloaded on this iPhone yet. Open the Translate Keys app, go to Languages, and tap Download next to \(name). You only need to do this once."
        case .unsupported:
            return "Apple's on-device translation can't translate English into this language on this iPhone. Pick a different language."
        case .failed(let detail):
            return "The translation didn't work (\(detail)). Nothing in your message was changed. Tap Try again."
        }
    }
}

enum TranslationService {
    /// Translates English text into the chosen language, entirely on the iPhone.
    /// Nothing is sent over the internet.
    static func translate(_ text: String, to target: TargetLanguage) async throws -> String {
        let cleaned = text.trimmed
        guard !cleaned.isEmpty else { throw TranslationFailure.emptyText }

        // Check first, so we can give a clear message instead of a vague system error.
        let availability = LanguageAvailability()
        let status = await availability.status(from: LanguageCatalog.english, to: target.language)
        switch status {
        case .installed:
            break
        case .supported:
            throw TranslationFailure.notDownloaded(target.englishName)
        default:
            throw TranslationFailure.unsupported
        }

        let session: TranslationSession
        if #available(iOS 26.4, *) {
            // "High fidelity" uses Apple's newer models when this iPhone has them,
            // and falls back to the classic model when it doesn't.
            session = TranslationSession(
                installedSource: LanguageCatalog.english,
                target: target.language,
                preferredStrategy: .highFidelity
            )
        } else {
            session = TranslationSession(
                installedSource: LanguageCatalog.english,
                target: target.language
            )
        }

        let response = try await session.translate(cleaned)
        return response.targetText
    }

    /// Turns any error into a message a person can act on.
    static func classify(_ error: Error, languageName: String) -> TranslationFailure {
        if let known = error as? TranslationFailure { return known }

        // Apple's error names aren't something we want to depend on, so we look at the text.
        let description = String(describing: error).lowercased()
        if description.contains("notinstalled") || description.contains("not installed") {
            return .notDownloaded(languageName)
        }
        if description.contains("unsupported") {
            return .unsupported
        }
        if description.contains("nothingtotranslate") {
            return .emptyText
        }
        return .failed(error.localizedDescription)
    }
}
