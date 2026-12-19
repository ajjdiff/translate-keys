import SwiftUI
import UIKit

/// What the keyboard can see in the text field right now.
struct FieldSnapshot: Equatable {
    var before: String      // text before the cursor
    var after: String       // text after the cursor
    var selected: String    // text the person highlighted (if any)

    var hasSelection: Bool { !selected.isEmpty }

    /// The text we would translate: the highlighted part, or everything near the cursor.
    var text: String { hasSelection ? selected : before + after }
}

/// Remembers the last insertion so "Undo" can take it back.
struct InsertRecord {
    let inserted: String    // exactly what we typed into the field
    let original: String    // what to put back on undo ("" means nothing to put back)

    /// The last few characters we inserted, used to check the cursor hasn't moved.
    var sentinel: String {
        let lastLine = inserted.components(separatedBy: "\n").last ?? inserted
        return String(lastLine.suffix(12))
    }
}

enum InsertMode {
    case addBelow   // keep your text, add the translation on a new line
    case addAfter   // keep your text, add the translation after it on the same line
    case replace    // swap your text for the translation (Undo is available)
}

@MainActor
final class KeyboardModel: ObservableObject {
    enum Phase: Equatable {
        case idle
        case translating
        case preview(String)
        case inserted
        case error(String)
    }

    // What the screen shows
    @Published var phase: Phase = .idle
    @Published var sourceText: String = ""
    @Published var languages: [TargetLanguage] = []
    @Published var isLoadingLanguages = true
    @Published var selectedID: String?
    @Published var favoriteIDs: Set<String> = []
    @Published var showPicker = false
    @Published var searchQuery = ""

    private let proxyProvider: () -> UITextDocumentProxy?
    private let defaults = UserDefaults.standard
    private var requestCounter = 0
    private var snapshotAtTranslate: FieldSnapshot?
    private var lastInsert: InsertRecord?

    init(proxyProvider: @escaping () -> UITextDocumentProxy?) {
        self.proxyProvider = proxyProvider
        favoriteIDs = Set(defaults.stringArray(forKey: "favorites") ?? [])
        selectedID = defaults.string(forKey: "lastTarget")
    }

    // MARK: Languages

    var selectedLanguage: TargetLanguage? {
        languages.first { $0.id == selectedID }
    }

    var favoriteLanguages: [TargetLanguage] {
        languages.filter { favoriteIDs.contains($0.id) }
    }

    var filteredLanguages: [TargetLanguage] {
        let query = Self.normalized(searchQuery.trimmed)
        let matches = languages.filter { language in
            query.isEmpty
                || Self.normalized(language.englishName).contains(query)
                || Self.normalized(language.nativeName).contains(query)
        }
        return matches.sorted { a, b in
            let aFavorite = favoriteIDs.contains(a.id)
            let bFavorite = favoriteIDs.contains(b.id)
            if aFavorite != bFavorite { return aFavorite }
            return a.englishName.localizedCaseInsensitiveCompare(b.englishName) == .orderedAscending
        }
    }

    private static func normalized(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
    }

    func reloadLanguages() {
        Task {
            let loaded = await LanguageCatalog.load()
            languages = loaded
            isLoadingLanguages = false
        }
    }

    func select(_ language: TargetLanguage) {
        selectedID = language.id
        defaults.set(language.id, forKey: "lastTarget")
        showPicker = false
        searchQuery = ""
        if case .error = phase { phase = .idle }
    }

    func toggleFavorite(_ language: TargetLanguage) {
        if favoriteIDs.contains(language.id) {
            favoriteIDs.remove(language.id)
        } else {
            favoriteIDs.insert(language.id)
        }
        defaults.set(Array(favoriteIDs), forKey: "favorites")
    }

    // MARK: Reading the text field

    private func readSnapshot() -> FieldSnapshot? {
        guard let proxy = proxyProvider() else { return nil }
        return FieldSnapshot(
            before: proxy.documentContextBeforeInput ?? "",
            after: proxy.documentContextAfterInput ?? "",
            selected: proxy.selectedText ?? ""
        )
    }

    /// Updates the "Your text" box. Only runs while nothing else is going on.
    func refreshSource() {
        guard phase == .idle, let snapshot = readSnapshot() else { return }
        sourceText = snapshot.text
    }

    func startOver() {
        requestCounter += 1
        phase = .idle
        refreshSource()
    }

    // MARK: Translating

    func translate() {
        guard let target = selectedLanguage else {
            phase = .error("Choose a language first. Tap the language name at the top.")
            return
        }
        guard let snapshot = readSnapshot(), !snapshot.text.trimmed.isEmpty else {
            phase = .error("I can't see any text yet. Type your message with the normal keyboard, then switch to this one. Some apps don't let keyboards read their text.")
            return
        }

        snapshotAtTranslate = snapshot
        requestCounter += 1
        let thisRequest = requestCounter
        phase = .translating

        Task {
            do {
                let output = try await TranslationService.translate(snapshot.text, to: target)
                guard thisRequest == requestCounter else { return }
                phase = .preview(output)
            } catch {
                guard thisRequest == requestCounter else { return }
                let failure = TranslationService.classify(error, languageName: target.englishName)
                phase = .error(failure.message)
            }
        }
    }

    // MARK: Inserting

    func insert(_ mode: InsertMode, translation: String) {
        guard let proxy = proxyProvider(), let original = snapshotAtTranslate else {
            phase = .error("I lost track of the text field. Tap Try again.")
            return
        }

        // Safety check: if the text changed since we read it, stop without touching anything.
        guard let now = readSnapshot(), now == original else {
            phase = .error("The text in the field changed after I read it, so I stopped without changing anything. Tap Try again.")
            return
        }

        // We move the cursor by counting characters, which is only safe for plain text.
        if !original.hasSelection && !original.after.isEmpty && !original.after.allSatisfy({ $0.isASCII }) {
            phase = .error("Your cursor is in the middle of text that has special characters. Move the cursor to the end of your message and tap Try again.")
            return
        }

        func moveCursorToEnd() {
            if !original.hasSelection && !original.after.isEmpty {
                proxy.adjustTextPosition(byCharacterOffset: original.after.count)
            }
        }

        switch mode {
        case .addBelow, .addAfter:
            let separator = (mode == .addBelow) ? "\n" : " "
            if original.hasSelection {
                // Typing over a selection replaces it, so we type the original back first.
                let combined = original.selected + separator + translation
                proxy.insertText(combined)
                lastInsert = InsertRecord(inserted: combined, original: original.selected)
            } else {
                moveCursorToEnd()
                let addition = separator + translation
                proxy.insertText(addition)
                lastInsert = InsertRecord(inserted: addition, original: "")
            }

        case .replace:
            if original.hasSelection {
                proxy.insertText(translation)
            } else {
                moveCursorToEnd()
                let count = original.before.count + original.after.count
                for _ in 0..<count { proxy.deleteBackward() }
                proxy.insertText(translation)
            }
            lastInsert = InsertRecord(inserted: translation, original: original.text)
        }

        phase = .inserted
    }

    func undoLastInsert() {
        guard let proxy = proxyProvider(), let record = lastInsert else {
            phase = .idle
            return
        }

        let before = proxy.documentContextBeforeInput ?? ""
        let nothingSelected = (proxy.selectedText ?? "").isEmpty
        guard nothingSelected, !record.sentinel.isEmpty, before.hasSuffix(record.sentinel) else {
            phase = .error("I can't undo safely because the cursor moved or the text changed. Use your app's own undo (shake the phone) or fix the text by hand.")
            return
        }

        for _ in 0..<record.inserted.count { proxy.deleteBackward() }
        if !record.original.isEmpty { proxy.insertText(record.original) }

        lastInsert = nil
        phase = .idle
        Task {
            try? await Task.sleep(nanoseconds: 250_000_000)
            refreshSource()
        }
    }
}
