# Devlog

## 0.1 (December 2026)

### Apple's translation refuses apps built for macOS 26.0

`TranslationSession(installedSource:target:)` answered `notInstalled` for Chinese and `unsupportedSourceLanguage` for Cantonese, although both language packs were on the Mac and `LanguageAvailability` said `installed`. The same code worked in another test program.

The difference was the SDK version recorded in the binary. With `vtool` we changed only that number in both programs: at 26.0 both failed, at 27.0 both worked, and 26.4 was enough. Seen on macOS 26.7.1. That is why `Package.swift` asks for macOS 26.4.

### The speech pack download shows no progress

`AssetInstallationRequest.progress` stayed at 0 during the whole Mandarin download, so it looked stuck. The real numbers are in the log of `mobileassetd`:

```bash
/usr/bin/log show --last 2m --info --predicate 'process == "mobileassetd" AND eventMessage CONTAINS "writtenBytes"'
```

### Confidence alone picks the wrong language

The first version took the transcript with the highest confidence. The Cantonese recognizer gave a lone "。" a confidence of 0.97 for messages without any recognized word, and a single character can beat a whole Mandarin sentence. Now confidence is multiplied by the number of words, and a transcript without a word is never chosen.

### Garbled English words: what did not help

People who mix English into Chinese lose exactly those words. Two repairs were tried on two real messages:

- Word hints (`AnalysisContext.contextualStrings`) changed nothing in the transcript.
- Apple's on-device language model, asked to repair words by their sound, kept them as they were.

Amplifying two quiet messages did not help either.

### Reading WhatsApp's window costs WhatsApp processor time

The Accessibility interface makes the other app do the work. Five reads a second kept WhatsApp at about 30 % of one processor core. Now the window is read every 1.5 seconds, and more often for one second after a click. That is about 8 %, and nothing is read while another app is in front.

### What WhatsApp 26.46.74 looks like from outside

- Folder: `~/Library/Group Containers/group.net.whatsapp.WhatsApp.shared`. The database is `ChatStorage.sqlite`, the audio is in `Message/Media` as ogg/opus, which `AVAudioFile` reads directly.
- `ZWAMESSAGE.ZMESSAGETYPE = 3` is a voice message, `ZISFROMME = 0` an incoming one.
- The audio file usually arrives within a second, before the message is played. It can come later without a change in the database, so the list is read every 2 seconds.
- A voice message bubble is an `AXStaticText`. Its label holds "voice message", the length, the time and the day.
