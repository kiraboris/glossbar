import AVFoundation
import Foundation
import Speech

/// The written text of one voice message in one spoken language.
public struct VoiceMessageTranscript: Sendable {
  public let spokenLanguageLocaleIdentifier: String
  public let transcriptText: String
  /// Average over all recognized characters, 0.0 (guess) to 1.0 (certain).
  public let averageRecognitionConfidence: Double

  /// A Chinese character counts as one word, and so does a run of letters or digits in another script. Punctuation counts nothing.
  public var recognizedWordCount: Int {
    var wordCount = 0
    var isInsideWord = false
    for character in transcriptText {
      let isChineseCharacter = character.unicodeScalars.contains { $0.properties.isIdeographic }
      let isLetterOrDigit = character.isLetter || character.isNumber
      if isChineseCharacter || (isLetterOrDigit && !isInsideWord) { wordCount += 1 }
      isInsideWord = isLetterOrDigit && !isChineseCharacter
    }
    return wordCount
  }

  /// How many words were probably heard right. A sure but tiny fragment scores lower than a full sentence.
  public var probablyCorrectWordCount: Double { averageRecognitionConfidence * Double(recognizedWordCount) }
}

public enum VoiceMessageTranscriptionError: LocalizedError {
  case spokenLanguageNotSupported(localeIdentifier: String)

  public var errorDescription: String? {
    switch self {
    case .spokenLanguageNotSupported(let localeIdentifier):
      return "macOS speech recognition does not support the locale \"\(localeIdentifier)\". Expected a locale from SpeechTranscriber.supportedLocales."
    }
  }
}

public func create_speech_transcriber(spokenLanguageLocaleIdentifier: String) async throws -> SpeechTranscriber {
  guard let supportedLocale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: spokenLanguageLocaleIdentifier)) else {
    throw VoiceMessageTranscriptionError.spokenLanguageNotSupported(localeIdentifier: spokenLanguageLocaleIdentifier)
  }
  return SpeechTranscriber(
    locale: supportedLocale, transcriptionOptions: [], reportingOptions: [], attributeOptions: [.transcriptionConfidence])
}

/// Downloads Apple's speech pack for the language if it is not on this Mac yet.
public func install_speech_pack_if_missing(spokenLanguageLocaleIdentifier: String) async throws {
  let speechTranscriber = try await create_speech_transcriber(spokenLanguageLocaleIdentifier: spokenLanguageLocaleIdentifier)
  if let speechPackInstallation = try await AssetInventory.assetInstallationRequest(supporting: [speechTranscriber]) {
    try await speechPackInstallation.downloadAndInstall()
  }
}

public func transcribe_voice_message(audioFileURL: URL, spokenLanguageLocaleIdentifier: String) async throws -> VoiceMessageTranscript {
  let speechTranscriber = try await create_speech_transcriber(spokenLanguageLocaleIdentifier: spokenLanguageLocaleIdentifier)
  let speechAnalyzer = SpeechAnalyzer(modules: [speechTranscriber])
  let audioFile = try AVAudioFile(forReading: audioFileURL)

  async let recognizedTextParts: [AttributedString] = speechTranscriber.results.reduce(into: []) { $0.append($1.text) }
  if let lastAudioSampleTime = try await speechAnalyzer.analyzeSequence(from: audioFile) {
    try await speechAnalyzer.finalizeAndFinish(through: lastAudioSampleTime)
  } else {
    await speechAnalyzer.cancelAndFinishNow()
  }

  var transcriptText = ""
  var confidenceSum = 0.0
  var characterCount = 0
  for recognizedTextPart in try await recognizedTextParts {
    for run in recognizedTextPart.runs {
      let runText = String(recognizedTextPart[run.range].characters)
      transcriptText += runText
      if let runConfidence = run.transcriptionConfidence {
        confidenceSum += runConfidence * Double(runText.count)
        characterCount += runText.count
      }
    }
  }
  return VoiceMessageTranscript(
    spokenLanguageLocaleIdentifier: spokenLanguageLocaleIdentifier,
    transcriptText: transcriptText.trimmingCharacters(in: .whitespacesAndNewlines),
    averageRecognitionConfidence: characterCount == 0 ? 0 : confidenceSum / Double(characterCount))
}
