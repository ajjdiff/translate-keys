# Translate Keys

A free iPhone keyboard that translates what you typed (English -> another language) on your iPhone,
using Apple's on-device Translation. No servers, no accounts, no analytics.

How you use it: type English with Apple's keyboard, switch to Translate Keys with the globe key,
pick a language, tap Translate, check the preview, then Add below / Add after / Replace (with Undo).

## Build it (free, from Windows)

1. Put this whole folder in a PUBLIC GitHub repository (see the chat instructions).
2. GitHub > Actions > "Build iPhone app (unsigned IPA)" > Run workflow. Wait ~5-10 minutes.
3. Open the finished run, download the artifact "TranslateKeys-unsigned-ipa", unzip it -> TranslateKeys.ipa.
4. Open Sideloadly on Windows, plug in your iPhone, drag in TranslateKeys.ipa, type your (spare) Apple ID, Start.
   Leave "Remove app extensions" OFF - the keyboard IS an extension.
5. iPhone: Settings > General > VPN & Device Management > trust your Apple ID.
   Settings > Privacy & Security > Developer Mode > On (the phone restarts).
6. Open Translate Keys, follow "Set up", download your languages.

With a free Apple ID the app expires after 7 days: re-sign it with Sideloadly (or its auto-refresh).

## Never put your Apple ID password in this repository, in a chat, or in any file.
Sideloadly asks for it on your own PC and sends it only to Apple.

## Files
- project.yml            - describes the Xcode project (XcodeGen builds it on the free Mac)
- .github/workflows/     - the free cloud build
- Shared/                - language list + translation code used by both the app and the keyboard
- Keyboard/              - the keyboard
- App/                   - the small companion app (setup + language downloads)
