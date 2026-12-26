import CoreGraphics
import Foundation
import Testing

@testable import VoiceMessageTranslation

private func create_voice_message(id: Int64, chatName: String, sentDateText: String, durationSeconds: Int) -> IncomingVoiceMessage {
  IncomingVoiceMessage(
    id: id, chatName: chatName, groupMemberName: nil, sentDate: create_test_date_formatter(format: "yyyy-MM-dd HH:mm").date(from: sentDateText)!,
    durationSeconds: durationSeconds, audioFileURL: URL(fileURLWithPath: "/voice-\(id).opus"))
}

private func create_test_date_formatter(format: String) -> DateFormatter {
  let testDateFormatter = DateFormatter()
  testDateFormatter.locale = Locale(identifier: "en_US_POSIX")
  testDateFormatter.dateFormat = format
  return testDateFormatter
}

private let storedVoiceMessages = [
  create_voice_message(id: 1, chatName: "Restaurant", sentDateText: "2026-12-24 16:29", durationSeconds: 8),
  create_voice_message(id: 2, chatName: "Restaurant", sentDateText: "2026-12-24 16:29", durationSeconds: 9),
  create_voice_message(id: 3, chatName: "Family", sentDateText: "2026-12-24 16:29", durationSeconds: 9),
  create_voice_message(id: 4, chatName: "Family", sentDateText: "2026-12-20 10:05", durationSeconds: 65),
  create_voice_message(id: 5, chatName: "Family", sentDateText: "2026-12-21 10:05", durationSeconds: 65),
  create_voice_message(id: 6, chatName: "Family", sentDateText: "2026-12-22 11:00", durationSeconds: 12),
  create_voice_message(id: 7, chatName: "Family", sentDateText: "2026-12-22 11:00", durationSeconds: 12),
]

private let bubbleLabelExpectations: [(bubbleLabelText: String, headerLabelText: String, expectedVoiceMessageID: Int64?)] = [
  ("voice message, 9 seconds, 24 December, 16:29", "Restaurant", 2),
  ("voice message, 8 seconds, 24 December, 16:29", "Restaurant", 1),
  ("voice message, 9 seconds, 24 December, 16:29", "\u{200E}Family, 4 members", 3),
  ("Voice message, 1 minute, 5 seconds, 21 December, 10:05", "Family", 5),
  // The minutes of the time must not be taken for the length.
  ("voice message, 7 seconds, 24 December, 16:29", "Restaurant", nil),
  // Two messages of the same minute and length cannot be told apart.
  ("voice message, 12 seconds, 22 December, 11:00", "Family", nil),
  ("voice message, 9 seconds, 24 December, 16:29", "Somebody else", nil),
  ("Photo, 9 seconds, 24 December, 16:29", "Restaurant", nil),
]

@Test(arguments: bubbleLabelExpectations)
func bubble_label_is_matched_to_the_stored_voice_message(bubbleLabelText: String, headerLabelText: String, expectedVoiceMessageID: Int64?) {
  let matchedVoiceMessage = find_incoming_voice_message_for_bubble(
    bubbleLabelText: bubbleLabelText, openChatHeaderLabelTexts: ["Search", headerLabelText], incomingVoiceMessages: storedVoiceMessages,
    timeOfDayFormatter: create_test_date_formatter(format: "HH:mm"))
  #expect(matchedVoiceMessage?.id == expectedVoiceMessageID)
}

@Test func twelve_hour_time_with_narrow_space_is_matched() {
  let matchedVoiceMessage = find_incoming_voice_message_for_bubble(
    bubbleLabelText: "voice message, 8 seconds, 4:29\u{202F}PM", openChatHeaderLabelTexts: ["Restaurant"], incomingVoiceMessages: storedVoiceMessages,
    timeOfDayFormatter: create_test_date_formatter(format: "h:mm a"))
  #expect(matchedVoiceMessage?.id == 1)
}

private let cardLayoutExpectations: [(messageAreaRightEdge: CGFloat, expectedLayout: TranslationCardLayout)] = [
  (1239, TranslationCardLayout(placement: .besideBubble, topLeftCorner: CGPoint(x: 930, y: 109), width: 301)),
  (1500, TranslationCardLayout(placement: .besideBubble, topLeftCorner: CGPoint(x: 930, y: 109), width: 320)),
  (1138, TranslationCardLayout(placement: .besideBubble, topLeftCorner: CGPoint(x: 930, y: 109), width: 200)),
  (1137, TranslationCardLayout(placement: .belowBubble, topLeftCorner: CGPoint(x: 622, y: 188), width: 300)),
]

@Test(arguments: cardLayoutExpectations)
func translation_card_moves_below_the_bubble_when_the_window_is_narrow(messageAreaRightEdge: CGFloat, expectedLayout: TranslationCardLayout) {
  let cardLayout = calculate_translation_card_layout(
    bubbleFrame: CGRect(x: 622, y: 109, width: 300, height: 71),
    messageAreaFrame: CGRect(x: 605, y: 62, width: messageAreaRightEdge - 605, height: 780))
  #expect(cardLayout == expectedLayout)
}
