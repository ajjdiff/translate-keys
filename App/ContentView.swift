import SwiftUI
import Translation

struct ContentView: View {
    var body: some View {
        TabView {
            SetupView()
                .tabItem { Label("Set up", systemImage: "keyboard") }
            LanguagesView()
                .tabItem { Label("Languages", systemImage: "globe") }
        }
    }
}

// MARK: - Set up

struct SetupView: View {
    @State private var practiceText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("1. Turn the keyboard on") {
                    Text("Open Settings, then General, Keyboard, Keyboards, Add New Keyboard, and choose Translate Keys. On some versions you can also find it under Settings, Apps, Translate Keys, Keyboards.")
                    Text("Leave \"Allow Full Access\" off. This keyboard doesn't need it, and it keeps everything on your iPhone.")
                }

                Section("2. Download your languages") {
                    Text("Open the Languages tab and tap Download next to each language you want. Each one is downloaded once, then works offline.")
                }

                Section("3. Use it in any app") {
                    Text("Type your message in English with the normal keyboard. Then tap the globe key (or press and hold it) and choose Translate Keys. Pick a language, tap Translate, check the preview, then choose Add below, Add after or Replace.")
                    Text("Tap the globe again to return to your normal keyboard.")
                }

                Section("Practice here") {
                    TextField("Type a message, then switch to Translate Keys", text: $practiceText, axis: .vertical)
                        .lineLimit(3...6)
                }

                Section("Good to know") {
                    Text("Translation happens on this iPhone using Apple's Translation. Your messages are not sent to any server, saved, or shared.")
                    Text("iOS switches to the normal keyboard in password fields, and a few apps don't let keyboards read their text.")
                }
            }
            .navigationTitle("Translate Keys")
        }
    }
}

// MARK: - Languages

struct LanguagesView: View {
    @State private var languages: [TargetLanguage] = []
    @State private var isLoading = true
    @State private var query = ""
    @State private var configuration: TranslationSession.Configuration?
    @State private var downloadingID: String?
    @State private var message: String?

    private var filtered: [TargetLanguage] {
        let text = query.trimmed
        if text.isEmpty { return languages }
        return languages.filter {
            $0.englishName.localizedCaseInsensitiveContains(text)
                || $0.nativeName.localizedCaseInsensitiveContains(text)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if let message {
                    Section {
                        Text(message)
                    }
                }

                if isLoading {
                    HStack {
                        ProgressView()
                        Text("Asking your iPhone which languages it supports...")
                    }
                } else if languages.isEmpty {
                    Text("Apple Translation didn't report any languages. This needs a real iPhone running iOS 26.4 or later.")
                } else {
                    Section("English to...") {
                        ForEach(filtered) { language in
                            row(for: language)
                        }
                    }
                }
            }
            .searchable(text: $query, prompt: "Search languages")
            .navigationTitle("Languages")
            .toolbar {
                Button("Refresh") {
                    Task { await reload() }
                }
            }
            .task { await reload() }
            .translationTask(configuration) { session in
                await download(using: session)
            }
        }
    }

    private func row(for language: TargetLanguage) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(language.englishName)
                Text(language.nativeName)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
            if language.readiness == .ready {
                Label("Ready", systemImage: "checkmark.circle.fill")
                    .labelStyle(.titleAndIcon)
                    .font(.caption)
                    .foregroundColor(.green)
            } else if downloadingID == language.id {
                ProgressView()
            } else {
                Button("Download") {
                    startDownload(language)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private func reload() async {
        let loaded = await LanguageCatalog.load()
        languages = loaded
        isLoading = false
    }

    private func startDownload(_ language: TargetLanguage) {
        message = nil
        downloadingID = language.id
        let newConfiguration = TranslationSession.Configuration(
            source: LanguageCatalog.english,
            target: language.language
        )
        if configuration == newConfiguration {
            configuration?.invalidate()
        } else {
            configuration = newConfiguration
        }
    }

    private func download(using session: TranslationSession) async {
        do {
            // iOS shows its own download sheet and asks for your permission.
            try await session.prepareTranslation()
            message = nil
        } catch {
            message = "The download didn't finish (\(error.localizedDescription)). Tap Download to try again."
        }
        downloadingID = nil
        await reload()
    }
}
