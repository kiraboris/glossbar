import Foundation
import Translation

/// Translates with the language packs that are already on this Mac. Throws if the pack for the source language is missing.
public func translate_transcript_to_english(transcriptText: String, sourceLanguageIdentifier: String) async throws -> String {
  let translationSession = TranslationSession(
    installedSource: Locale.Language(identifier: sourceLanguageIdentifier), target: Locale.Language(identifier: "en"))
  return try await translationSession.translate(transcriptText).targetText
}
