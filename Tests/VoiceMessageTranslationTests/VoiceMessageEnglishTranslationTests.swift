import Foundation
import Testing

@testable import VoiceMessageTranslation

private func create_transcript_candidate(_ spokenLanguage: SpokenLanguage, text: String, confidence: Double) -> VoiceMessageTranscriptCandidate {
  VoiceMessageTranscriptCandidate(
    spokenLanguage: spokenLanguage,
    transcript: VoiceMessageTranscript(
      spokenLanguageLocaleIdentifier: spokenLanguage.speechLocaleIdentifier, transcriptText: text, averageRecognitionConfidence: confidence))
}

@Test func full_sentence_beats_a_more_confident_fragment() {
  let chosenCandidate = choose_transcript_with_most_correct_words(candidates: [
    create_transcript_candidate(.mandarin, text: "我觉得他们一定会有自己的系统。", confidence: 0.6),
    create_transcript_candidate(.cantonese, text: "我。", confidence: 0.9),
    create_transcript_candidate(.english, text: "What did the engage in your water, how many people", confidence: 0.39),
  ])
  #expect(chosenCandidate?.spokenLanguage == .mandarin)
}

@Test func equally_long_transcripts_are_decided_by_confidence() {
  let chosenCandidate = choose_transcript_with_most_correct_words(candidates: [
    create_transcript_candidate(.mandarin, text: "马屋。", confidence: 0.58),
    create_transcript_candidate(.cantonese, text: "晚安。", confidence: 0.92),
  ])
  #expect(chosenCandidate?.spokenLanguage == .cantonese)
}

@Test func transcript_without_any_word_is_never_chosen() {
  #expect(
    choose_transcript_with_most_correct_words(candidates: [
      create_transcript_candidate(.mandarin, text: "", confidence: 0),
      create_transcript_candidate(.cantonese, text: "。", confidence: 0.97),
    ]) == nil)
}

@Test(arguments: [("", 0), ("。", 0), ("晚安。", 2), ("选择一个 set menu吧", 7), ("It opens at 7.", 4)])
func words_are_counted_across_scripts(transcriptText: String, expectedWordCount: Int) {
  #expect(create_transcript_candidate(.mandarin, text: transcriptText, confidence: 1).transcript.recognizedWordCount == expectedWordCount)
}

/// Clear computer speech with a known text. If this fails, no real voice message can work.
@Test(arguments: [
  ("Tingting", "你好，今天晚上餐厅七点开门。", SpokenLanguage.mandarin, ["restaurant", "7"]),
  ("Sinji", "你好，今晚餐廳七點開門。", SpokenLanguage.cantonese, ["restaurant", "7"]),
  ("Samantha", "Hello, the restaurant opens at seven tonight.", SpokenLanguage.english, ["restaurant"]),
])
func clear_computer_speech_is_translated(voiceName: String, spokenText: String, spokenLanguage: SpokenLanguage, expectedEnglishWords: [String]) async throws {
  let audioFileURL = FileManager.default.temporaryDirectory.appending(path: "computer-speech-\(UUID().uuidString).aiff")
  let speechSynthesis = try Process.run(URL(fileURLWithPath: "/usr/bin/say"), arguments: ["-v", voiceName, "-o", audioFileURL.path, spokenText])
  speechSynthesis.waitUntilExit()
  try #require(speechSynthesis.terminationStatus == 0)

  let englishTranslation = try await translate_voice_message_to_english(audioFileURL: audioFileURL)
  #expect(englishTranslation.spokenLanguage == spokenLanguage)
  let englishText = englishTranslation.englishText.lowercased().replacingOccurrences(of: "seven", with: "7")
  for expectedEnglishWord in expectedEnglishWords {
    #expect(englishText.contains(expectedEnglishWord), "English text was: \(englishTranslation.englishText)")
  }
}
