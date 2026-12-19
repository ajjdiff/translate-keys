import SwiftUI

// MARK: - Shared look

private struct PanelButton: ViewModifier {
    var prominent = false

    func body(content: Content) -> some View {
        content
            .font(.system(size: 15, weight: .semibold))
            .frame(maxWidth: .infinity)
            .frame(height: 38)
            .foregroundColor(prominent ? Color.white : Color.primary)
            .background(prominent ? Color.accentColor : Color(uiColor: .systemBackground))
            .cornerRadius(9)
    }
}

private extension View {
    func panelButton(prominent: Bool = false) -> some View {
        modifier(PanelButton(prominent: prominent))
    }
}

// MARK: - Root

struct KeyboardRootView: View {
    @ObservedObject var model: KeyboardModel

    var body: some View {
        ZStack {
            Color(uiColor: .secondarySystemBackground)
            if model.showPicker {
                LanguagePickerView(model: model)
            } else {
                MainPanelView(model: model)
            }
        }
    }
}

// MARK: - Main panel

struct MainPanelView: View {
    @ObservedObject var model: KeyboardModel

    var body: some View {
        VStack(spacing: 8) {
            header
            favoritesRow
            content
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.top, 8)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text("English")
                .font(.subheadline)
                .foregroundColor(.secondary)
            Image(systemName: "arrow.right")
                .font(.footnote)
                .foregroundColor(.secondary)
            Button {
                model.showPicker = true
            } label: {
                HStack(spacing: 4) {
                    Text(model.selectedLanguage?.englishName ?? "Choose a language")
                        .font(.system(size: 15, weight: .semibold))
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.footnote)
                }
                .padding(.horizontal, 10)
                .frame(height: 32)
                .background(Color(uiColor: .systemBackground))
                .cornerRadius(8)
            }
            .buttonStyle(.plain)
            Spacer()
        }
    }

    private var favoritesRow: some View {
        Group {
            if model.favoriteLanguages.isEmpty {
                Text("Tip: open the language list and tap the star to keep favorites here.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(model.favoriteLanguages) { language in
                            Button {
                                model.select(language)
                            } label: {
                                Text(language.englishName)
                                    .font(.system(size: 13, weight: .medium))
                                    .padding(.horizontal, 10)
                                    .frame(height: 28)
                                    .foregroundColor(model.selectedID == language.id ? Color.white : Color.primary)
                                    .background(model.selectedID == language.id ? Color.accentColor : Color(uiColor: .systemBackground))
                                    .cornerRadius(14)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .idle:
            idleView
        case .translating:
            translatingView
        case .preview(let translation):
            previewView(translation)
        case .inserted:
            insertedView
        case .error(let message):
            errorView(message)
        }
    }

    private var idleView: some View {
        VStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Your text")
                    .font(.caption)
                    .foregroundColor(.secondary)
                ScrollView {
                    Text(model.sourceText.isEmpty
                         ? "Nothing yet. Type your message with the normal keyboard, then switch to this one."
                         : model.sourceText)
                        .font(.callout)
                        .foregroundColor(model.sourceText.isEmpty ? Color.secondary : Color.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 70)
            }
            .padding(8)
            .background(Color(uiColor: .systemBackground))
            .cornerRadius(9)

            Button {
                model.translate()
            } label: {
                Text("Translate").panelButton(prominent: true)
            }
            .buttonStyle(.plain)
            .disabled(model.sourceText.trimmed.isEmpty || model.selectedLanguage == nil)
            .opacity(model.sourceText.trimmed.isEmpty || model.selectedLanguage == nil ? 0.45 : 1)

            Text("Translates on this iPhone. Nothing is sent anywhere.")
                .font(.caption2)
                .foregroundColor(.secondary)
        }
    }

    private var translatingView: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Translating on your iPhone...")
                .font(.callout)
                .foregroundColor(.secondary)
            Button {
                model.startOver()
            } label: {
                Text("Cancel").panelButton()
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 24)
    }

    private func previewView(_ translation: String) -> some View {
        VStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Preview in \(model.selectedLanguage?.englishName ?? "your language")")
                    .font(.caption)
                    .foregroundColor(.secondary)
                ScrollView {
                    Text(translation)
                        .font(.callout)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 78)
            }
            .padding(8)
            .background(Color(uiColor: .systemBackground))
            .cornerRadius(9)

            HStack(spacing: 6) {
                Button {
                    model.insert(.addBelow, translation: translation)
                } label: {
                    Text("Add below").panelButton(prominent: true)
                }
                .buttonStyle(.plain)

                Button {
                    model.insert(.addAfter, translation: translation)
                } label: {
                    Text("Add after").panelButton()
                }
                .buttonStyle(.plain)

                Button {
                    model.insert(.replace, translation: translation)
                } label: {
                    Text("Replace").panelButton()
                }
                .buttonStyle(.plain)
            }

            Button {
                model.startOver()
            } label: {
                Text("Discard preview")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
            .buttonStyle(.plain)
        }
    }

    private var insertedView: some View {
        VStack(spacing: 10) {
            Text("Done. Tap the globe to go back to your normal keyboard.")
                .font(.callout)
                .multilineTextAlignment(.center)
                .padding(.top, 14)
            HStack(spacing: 6) {
                Button {
                    model.undoLastInsert()
                } label: {
                    Text("Undo").panelButton()
                }
                .buttonStyle(.plain)

                Button {
                    model.startOver()
                } label: {
                    Text("Translate again").panelButton()
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func errorView(_ message: String) -> some View {
        VStack(spacing: 10) {
            ScrollView {
                Text(message)
                    .font(.callout)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 84)
            .padding(8)
            .background(Color(uiColor: .systemBackground))
            .cornerRadius(9)

            Button {
                model.startOver()
            } label: {
                Text("Try again").panelButton(prominent: true)
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Language picker

struct LanguagePickerView: View {
    @ObservedObject var model: KeyboardModel

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Button {
                    model.showPicker = false
                    model.searchQuery = ""
                } label: {
                    Label("Back", systemImage: "chevron.left")
                        .font(.system(size: 15, weight: .medium))
                }
                .buttonStyle(.plain)

                Spacer()

                Text(model.searchQuery.isEmpty ? "Type below to search" : model.searchQuery)
                    .font(.system(size: 15))
                    .foregroundColor(model.searchQuery.isEmpty ? Color.secondary : Color.primary)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.top, 8)

            languageList

            SearchKeypad(query: $model.searchQuery)
                .padding(.horizontal, 6)
                .padding(.bottom, 4)
        }
    }

    @ViewBuilder
    private var languageList: some View {
        if model.isLoadingLanguages {
            VStack {
                Spacer()
                ProgressView()
                Spacer()
            }
            .frame(maxWidth: .infinity)
        } else if model.languages.isEmpty {
            Text("Apple Translation didn't report any languages. This needs a real iPhone on iOS 26.4 or later. Open the Translate Keys app to check.")
                .font(.callout)
                .foregroundColor(.secondary)
                .padding(10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else if model.filteredLanguages.isEmpty {
            Text("No language matches \"\(model.searchQuery)\".")
                .font(.callout)
                .foregroundColor(.secondary)
                .padding(10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(model.filteredLanguages) { language in
                        LanguageRow(model: model, language: language)
                        Divider()
                    }
                }
                .padding(.horizontal, 10)
            }
        }
    }
}

struct LanguageRow: View {
    @ObservedObject var model: KeyboardModel
    let language: TargetLanguage

    var body: some View {
        HStack(spacing: 8) {
            Button {
                model.select(language)
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(language.englishName)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.primary)
                        Text(language.nativeName)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    if language.readiness == .needsDownload {
                        Text("Download in app")
                            .font(.caption2)
                            .foregroundColor(.orange)
                    }
                    if model.selectedID == language.id {
                        Image(systemName: "checkmark")
                            .foregroundColor(.accentColor)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                model.toggleFavorite(language)
            } label: {
                Image(systemName: model.favoriteIDs.contains(language.id) ? "star.fill" : "star")
                    .foregroundColor(model.favoriteIDs.contains(language.id) ? Color.yellow : Color.secondary)
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Favorite")
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Small search keypad (letters only, for the language search)

struct SearchKeypad: View {
    @Binding var query: String

    private let rows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]

    var body: some View {
        VStack(spacing: 5) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 4) {
                    ForEach(Array(row), id: \.self) { letter in
                        Button {
                            query.append(letter)
                        } label: {
                            Text(String(letter))
                                .font(.system(size: 17))
                                .foregroundColor(.primary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 33)
                                .background(Color(uiColor: .systemBackground))
                                .cornerRadius(6)
                        }
                        .buttonStyle(.plain)
                    }
                    if row == rows.last {
                        Button {
                            if !query.isEmpty { query.removeLast() }
                        } label: {
                            Image(systemName: "delete.left")
                                .foregroundColor(.primary)
                                .frame(width: 44, height: 33)
                                .background(Color(uiColor: .tertiarySystemBackground))
                                .cornerRadius(6)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Delete")
                    }
                }
            }
        }
    }
}
