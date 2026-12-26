<img src="docs/icon.png" width="96" alt="GlossBar icon">

# GlossBar

**Read Chinese voice messages in English, right inside WhatsApp for Mac.**

GlossBar puts a Translate button beside every voice message you receive in the WhatsApp desktop app. Click it, and the English text opens next to the message, with the Chinese below it.

<img src="docs/translate.png" width="640" alt="A voice message with the Translate button, and the same message with its English text beside it">

It understands Mandarin, Cantonese and English, and finds out by itself which one it hears. Everything runs on your Mac with the speech recognition and translation that come with macOS. There is no account, no API key and no fee.

GlossBar is an independent project. It is not made, endorsed or supported by WhatsApp or Meta.

## What it does not do well

- **English words inside Chinese speech get garbled.** "Set menu" can come out as "seminu". If the speaker mixes languages a lot, you get the gist but not the names.
- **Quiet or unclear messages** can give no text at all.
- **Other dialects** have not been tested.

Don't rely on it for anything where a wrong word matters.

## Requirements

- macOS 26.4 or later on Apple Silicon.
- The WhatsApp desktop app from WhatsApp, running in English. GlossBar finds voice messages by the English words "voice message" that WhatsApp reports to macOS. WhatsApp Web in a browser is not supported.
- It was built against WhatsApp 26.46.74. A WhatsApp update can break it.

## Install

I don't have an Apple Developer account at the moment, so the release bundle is not signed.
Download `GlossBar-0.1.zip`, unzip it, and run:

```bash
bash ~/Downloads/GlossBar-0.1/install.sh
```

This copies `GlossBar.app` to `~/Applications`, clears the download quarantine flag, and adds a launch agent named after the app's bundle ID so GlossBar starts at login. To remove it, run `uninstall.sh` from the same folder.

Then switch on GlossBar under **System Settings > Privacy & Security > Accessibility**. The Translate buttons stay invisible until you do. macOS may also ask whether GlossBar can access data from other apps. That is the folder with WhatsApp's voice messages.

After an update you may have to switch the Accessibility permission off and on again, because an unsigned app counts as a new one for macOS.

The first translation can take several minutes: macOS downloads Apple's speech packs for the languages it doesn't have yet (the Mandarin one is 143 MB). After that it works offline. The first translation after each start takes about 10 seconds, later ones 1 to 2.

## How it works

**Finding the message.** WhatsApp for Mac saves each voice message as an audio file and lists it in a local database. GlossBar reads that list and never writes to it. Through the macOS Accessibility interface it asks where the voice message bubbles are on screen, and matches each one by chat, time and length. If two messages fit equally well, it shows no button instead of guessing.

**Showing the button.** The buttons and texts are small windows of GlossBar's own, placed above WhatsApp. WhatsApp itself is not changed. They disappear while you scroll and come back when you stop.

**Translating.** Each message is transcribed as Mandarin, Cantonese and English. The transcript with the most words that were probably heard right wins and is translated.

**The list.** The menu bar icon opens a window with your latest voice messages from all chats, each with its own Translate button. It keeps working if a WhatsApp update breaks the buttons.

## Security and privacy

- Audio and text stay on your Mac. GlossBar contains no network code. The speech packs are downloaded by macOS.
- Nothing is translated until you click.
- The Accessibility permission would let an app read and control every window. GlossBar uses it only on WhatsApp's window, only while WhatsApp is in front, and presses nothing. The code for it is in `Sources/GlossBar/WhatsAppWindowReader.swift`.
- Translations are kept in memory and are gone when GlossBar quits. The log holds counts, times and error messages, but no names and no message text.
- The build is signed ad hoc, so Gatekeeper blocks it when opened from a download. `install.sh` removes the quarantine flag to get past this. Read the script before running it.

## Build

Needs Xcode 26.4 or later. It was built with Xcode 27.1.

```bash
./build.sh
```

This packages `dist/GlossBar-0.1.zip` with the app, the install scripts and this README. By default the app is signed ad hoc with the bundle ID `local.glossbar`. For a signed release, set these before running `build.sh`:

| Variable | Meaning |
|---|---|
| `BUNDLE_ID` | Bundle identifier, also used as the launch agent label |
| `SIGN_ID` | Code-signing identity, e.g. `Developer ID Application: Your Name (TEAMID)`. Signs with the hardened runtime. |
| `NOTARY_PROFILE` | A `notarytool` keychain profile. When set, the app is notarized and the ticket stapled. |

Tests, and the style check:

```bash
swift test
swift format lint --strict --recursive --configuration .swift-format Package.swift Sources Tests scripts/make-icon.swift
```

One test speaks known sentences with the Mac's own Mandarin, Cantonese and English voices and translates them. To see what GlossBar hears in an audio file of your own:

```bash
swift run TranslateVoiceMessageFile message.opus
```

Quirks of macOS and WhatsApp that shaped the code are in the [devlog](docs/DEVLOG.md).

## Files

- Log: `~/Library/Logs/GlossBar.log`
- Launch agent: `~/Library/LaunchAgents/<bundle ID>.plist`

## License

MIT, see [LICENSE](LICENSE).
