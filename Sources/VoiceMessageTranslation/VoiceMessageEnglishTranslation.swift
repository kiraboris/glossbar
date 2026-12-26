import Foundation

/// One spoken language the translator tries on a voice message.
public struct SpokenLanguage: Sendable, Equatable {
  /// Locale for Apple's speech recognition, e.g. "zh_CN".
  public let speechLocaleIdentifier: String
  /// Language for Apple's translation, e.g. "zh-Hans".
  public let translationLanguageIdentifier: String
  public let displayName: String

  public static let mandarin = SpokenLanguage(
    speechLocaleIdentifier: "zh_CN", translationLanguageIdentifier: "zh-Hans", displayName: "Mandarin")
  public static let cantonese = SpokenLanguage(
    speechLocaleIdentifier: "yue_CN", translationLanguageIdentifier: "yue", displayName: "Cantonese")
  public static let english = SpokenLanguage(
    speechLocaleIdentifier: "en_US", translationLanguageIdentifier: "en", displayName: "English")
  public static let triedOnEveryVoiceMessage: [SpokenLanguage] = [.mandarin, .cantonese, .english]
}

public struct VoiceMessageTranscriptCandidate: Sendable {
  public let spokenLanguage: SpokenLanguage
  public let transcript: VoiceMessageTranscript
}

public struct VoiceMessageEnglishTranslation: Sendable {
  public let spokenLanguage: SpokenLanguage
  public let transcriptText: String
  public let englishText: String
  public let averageRecognitionConfidence: Double
}

public enum VoiceMessageEnglishTranslationError: LocalizedError {
  case noWordsRecognized

  public var errorDescription: String? {
    switch self {
    case .noWordsRecognized:
      return "No words recognized. Expected speech in Mandarin, Cantonese or English."
    }
  }
}

public func transcribe_voice_message_in_every_spoken_language(audioFileURL: URL) async throws -> [VoiceMessageTranscriptCandidate] {
  var candidates: [VoiceMessageTranscriptCandidate] = []
  for spokenLanguage in SpokenLanguage.triedOnEveryVoiceMessage {
    try await install_speech_pack_if_missing(spokenLanguageLocaleIdentifier: spokenLanguage.speechLocaleIdentifier)
    let transcript = try await transcribe_voice_message(
      audioFileURL: audioFileURL, spokenLanguageLocaleIdentifier: spokenLanguage.speechLocaleIdentifier)
    candidates.append(VoiceMessageTranscriptCandidate(spokenLanguage: spokenLanguage, transcript: transcript))
  }
  return candidates
}

/// The wrong language is heard as few words or with low confidence, so the transcript with the most probably correct words is taken.
public func choose_transcript_with_most_correct_words(candidates: [VoiceMessageTranscriptCandidate]) -> VoiceMessageTranscriptCandidate? {
  candidates
    .filter { $0.transcript.recognizedWordCount > 0 }
    .max { $0.transcript.probablyCorrectWordCount < $1.transcript.probablyCorrectWordCount }
}

public func translate_voice_message_to_english(audioFileURL: URL) async throws -> VoiceMessageEnglishTranslation {
  let candidates = try await transcribe_voice_message_in_every_spoken_language(audioFileURL: audioFileURL)
  guard let chosenCandidate = choose_transcript_with_most_correct_words(candidates: candidates) else {
    throw VoiceMessageEnglishTranslationError.noWordsRecognized
  }
  let transcriptText = chosenCandidate.transcript.transcriptText
  let englishText =
    chosenCandidate.spokenLanguage == .english
    ? transcriptText
    : try await translate_transcript_to_english(
      transcriptText: transcriptText,
      sourceLanguageIdentifier: chosenCandidate.spokenLanguage.translationLanguageIdentifier)
  return VoiceMessageEnglishTranslation(
    spokenLanguage: chosenCandidate.spokenLanguage,
    transcriptText: transcriptText,
    englishText: englishText,
    averageRecognitionConfidence: chosenCandidate.transcript.averageRecognitionConfidence)
}
