import Foundation
import Observation
import VoiceMessageTranslation

enum VoiceMessageTranslationProgress {
  case translating
  case translated(VoiceMessageEnglishTranslation)
  case failed(errorText: String)
}

@Observable
final class VoiceMessagePanelState {
  private(set) var incomingVoiceMessages: [IncomingVoiceMessage] = []
  private(set) var translationProgressByVoiceMessageID: [Int64: VoiceMessageTranslationProgress] = [:]
  private(set) var voiceMessageListErrorText: String?

  /// The database does not change when an audio file arrives after its message, so the list is read every 2 seconds.
  func watch_incoming_voice_messages() async {
    while !Task.isCancelled {
      reload_incoming_voice_messages()
      try? await Task.sleep(for: .seconds(2))
    }
  }

  private func reload_incoming_voice_messages() {
    do {
      let fetchedVoiceMessages = try fetch_incoming_voice_messages(
        whatsAppSharedFolderURL: whatsAppSharedFolderURL, maximumCount: 200)
      if fetchedVoiceMessages != incomingVoiceMessages {
        incomingVoiceMessages = fetchedVoiceMessages
        write_glossbar_log_line("voice message list: \(fetchedVoiceMessages.count) incoming voice messages")
      }
      voiceMessageListErrorText = nil
    } catch {
      if voiceMessageListErrorText != error.localizedDescription {
        write_glossbar_log_line("voice message list error: \(error.localizedDescription)")
      }
      voiceMessageListErrorText = error.localizedDescription
    }
  }

  func translate_incoming_voice_message(_ incomingVoiceMessage: IncomingVoiceMessage) async {
    translationProgressByVoiceMessageID[incomingVoiceMessage.id] = .translating
    let startDate = Date()
    do {
      let englishTranslation = try await translate_voice_message_to_english(audioFileURL: incomingVoiceMessage.audioFileURL)
      translationProgressByVoiceMessageID[incomingVoiceMessage.id] = .translated(englishTranslation)
      write_glossbar_log_line(
        "voice message \(incomingVoiceMessage.id) translated from \(englishTranslation.spokenLanguage.displayName), "
          + "confidence \(englishTranslation.averageRecognitionConfidence), \(Date().timeIntervalSince(startDate)) seconds")
    } catch {
      translationProgressByVoiceMessageID[incomingVoiceMessage.id] = .failed(errorText: error.localizedDescription)
      write_glossbar_log_line("voice message \(incomingVoiceMessage.id) translation error: \(error.localizedDescription)")
    }
  }
}
