# ProofReader for macOS

Proofread, rewrite and summarize text with AI, right where you type. Select text in any app, press **Cmd+Shift+P**, and it is corrected in place. Works with any OpenAI-compatible API (OpenAI, Gemini, Ollama, …).

Also available [for Windows](https://github.com/ProofReaderApp/windows).

## Features

- **System-wide shortcut**: `Cmd+Shift+P` proofreads the selected text in any app and replaces it in place, through macOS Services
- **Menu bar app**: always one click away, starts at login
- **Goals**: fix grammar and spelling, make the text professional, friendly or concise, or summarize it
- **Diff view**: word-level highlighting of grammar corrections
- **Follow-up prompts**: refine a result with additional instructions

## Download

The latest signed and notarized DMG is on the [Releases](https://github.com/ProofReaderApp/macos/releases) page. Open it and drag **ProofReader** to **Applications**.

## Configuration

ProofReader opens its settings on first launch. Click the **ProofReader** icon in the menu bar, then enter:

- **API URL**: the base URL of the API, e.g. `https://api.openai.com/v1` or `https://generativelanguage.googleapis.com/v1beta/openai/`
- **API Key**: your secret API key
- **Model**: the model name, e.g. `gpt-4o` or `gemini-3.8-flash`

Click **Test Connection**, then **Save & Close**. Open the settings again later with the gear button.

## Usage

**Anywhere:** select text in any app (Notes, Mail, a browser, …) and press `Cmd+Shift+P`, or choose **Services > Proofread with ProofReader** from the app menu. The selection is replaced with the corrected text.

*You can change the shortcut in **System Settings > Keyboard > Keyboard Shortcuts > Services > Text**.*

**Menu bar:** click the menu bar icon to:

- paste or type text and pick a goal
- run it and compare the result with the original in the diff view
- send follow-up instructions to refine the result
- copy the result (`Cmd+Option+C`)

## Architecture

Swift and SwiftUI, a `MenuBarExtra` app with a macOS Service for the system-wide shortcut.

| Folder                            | Contents                                                       |
|-----------------------------------|--------------------------------------------------------------- |
| `ProofReader/Views`               | Proofreading and settings views, the diff-aware text editor    |
| `ProofReader/Services`            | API client, macOS Service handler, settings, diff, updater     |
| `ProofReader/Enums`               | Proofreading goals and their prompts                           |
| `ProofReader/Supporting Files`    | Info.plist (Service definition), localizations, app icon       |
| `scripts`                         | Release and appcast scripts, also run by the GitHub workflow   |

## Building

Open `ProofReader.xcodeproj` in Xcode, select the **ProofReader** scheme and **My Mac**, then **Run** (Cmd+R).

### Build release DMG

1. Install [create-dmg](https://github.com/create-dmg/create-dmg): `brew install create-dmg`.
2. Install the **Developer ID Application** certificate for the team into the login keychain.
3. Store notarization credentials under the profile name `ProofReader`:
   ```sh
   xcrun notarytool store-credentials ProofReader --apple-id <apple-id> --team-id CGBRB86RM7
   ```
4. `scripts/release.sh [version]` builds the app signed with Developer ID and packs it into a notarized and stapled `build/ProofReader-<version>.dmg`. Passing a version updates `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` first.

#### Signing DMG and generating appcast

To sign updates on your Mac, import the existing private key (ask a maintainer for the key file) into your login keychain. ProofReader's key is kept under its own keychain account, `proofreader`, so Sparkle keys of other apps stay untouched.

1. Download `Sparkle-<version>.tar.xz` from the [Sparkle releases](https://github.com/sparkle-project/Sparkle/releases) and extract it.
2. Import the key:
   ```sh
   <Sparkle>/bin/generate_keys --account proofreader -f <key file>
   ```
3. Check that it prints the same public key as `SUPublicEDKey` in `Info.plist`, then delete the key file:
   ```sh
   <Sparkle>/bin/generate_keys --account proofreader -p
   ```

To hand the key to someone else, or to set the repository secret again, export it with `generate_keys --account proofreader -x <file>`.

With the release setup above done and the key installed:

```sh
scripts/release.sh 2.1.0
SPARKLE_BIN=<Sparkle>/bin scripts/appcast.sh 2.1.0 build/ProofReader-2.1.0.dmg "Release notes"
```

This writes `build/ProofReader-2.1.0.dmg` and `build/appcast.xml`, signed with the key from the keychain. To publish by hand, attach both files to a GitHub release tagged `v2.1.0`, the tag the appcast's download link points to. `release.sh` also bumps the version in the project file; commit that change.

## Requirements

- macOS 15.0 or later
- An API key from an OpenAI-compatible provider

## License

MIT, see [LICENSE](LICENSE).
