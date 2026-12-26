import Foundation
import VoiceMessageTranslation

// Usage: TranslateVoiceMessageFile <audio file> [<audio file> ...]
// Prints what every spoken language heard, then the translation the panel would show.
setvbuf(stdout, nil, _IOLBF, 0)
for audioFilePath in CommandLine.arguments.dropFirst() {
  let audioFileURL = URL(fileURLWithPath: audioFilePath)
  let startDate = Date()
  print("file: \(audioFileURL.lastPathComponent)")
  do {
    for candidate in try await transcribe_voice_message_in_every_spoken_language(audioFileURL: audioFileURL) {
      let confidence = candidate.transcript.averageRecognitionConfidence.formatted(.number.precision(.fractionLength(2)))
      print("  \(candidate.spokenLanguage.displayName) \(confidence): \(candidate.transcript.transcriptText)")
    }
    print("  seconds for all languages: \(Date().timeIntervalSince(startDate).formatted(.number.precision(.fractionLength(1))))")
    let englishTranslation = try await translate_voice_message_to_english(audioFileURL: audioFileURL)
    print("  shown (\(englishTranslation.spokenLanguage.displayName)): \(englishTranslation.englishText)")
  } catch {
    print("  error: \(error.localizedDescription)")
  }
}
