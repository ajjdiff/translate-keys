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
    /// Translates English text into the chosen language.
    /// Uses Apple's on-device Translation framework for built-in languages,
    /// and routes Moroccan Darija ("ary") over HTTPS (requires Full Access).
    static func translate(_ text: String, to target: TargetLanguage) async throws -> String {
        let cleaned = text.trimmed
        guard !cleaned.isEmpty else { throw TranslationFailure.emptyText }

        // Route Moroccan Darija through the online endpoint.
        if target.id == LanguageCatalog.moroccanDarija.id {
            return try await translateDarijaOnline(cleaned)
        }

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

    /// Translates English text into Moroccan Darija (ary) via Google's translation endpoint.
    private static func translateDarijaOnline(_ text: String) async throws -> String {
        var components = URLComponents(string: "https://googleapis.com")
        components?.queryItems = [
            URLQueryItem(name: "client", value: "gtx"),
            URLQueryItem(name: "sl", value: "en"),
            URLQueryItem(name: "tl", value: "ary"),
            URLQueryItem(name: "dt", value: "t"),
            URLQueryItem(name: "q", value: text)
        ]

        guard let url = components?.url else {
            throw TranslationFailure.failed("invalid translation URL")
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 10

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw TranslationFailure.failed("HTTP \(http.statusCode)")
        }

        // Response structure: [ [ ["translated chunk", "original chunk", ...], ... ], ... ]
        guard
            let root = try JSONSerialization.jsonObject(with: data) as? [Any],
            let sentences = root.first as? [Any]
        else {
            throw TranslationFailure.failed("unexpected response format")
        }

        let translated = sentences
            .compactMap { ($0 as? [Any])?.first as? String }
            .joined()
            .trimmed

        guard !translated.isEmpty else {
            throw TranslationFailure.failed("empty translation returned")
        }

        return translated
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
