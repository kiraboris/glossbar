import CoreGraphics
import Foundation

/// Finds the stored voice message that belongs to a voice message bubble on screen.
/// Returns nil if no message or more than one message fits, because a translation beside the wrong bubble is worse than no button.
/// - Parameter bubbleLabelText: What WhatsApp reports for the bubble. In English it holds "voice message", the length, the time and the day.
/// - Parameter openChatHeaderLabelTexts: Labels at the top of the WhatsApp window. One of them holds the name of the open chat.
public func find_incoming_voice_message_for_bubble(
  bubbleLabelText: String, openChatHeaderLabelTexts: [String], incomingVoiceMessages: [IncomingVoiceMessage],
  timeOfDayFormatter: DateFormatter = create_whatsapp_time_of_day_formatter()
) -> IncomingVoiceMessage? {
  let normalizedBubbleLabel = normalize_whatsapp_label(bubbleLabelText)
  guard normalizedBubbleLabel.localizedCaseInsensitiveContains("voice message") else { return nil }
  let normalizedHeaderLabels = openChatHeaderLabelTexts.map(normalize_whatsapp_label)

  let voiceMessagesWithSameChatTimeAndLength = incomingVoiceMessages.filter { incomingVoiceMessage in
    let chatName = normalize_whatsapp_label(incomingVoiceMessage.chatName)
    let timeOfDay = normalize_whatsapp_label(timeOfDayFormatter.string(from: incomingVoiceMessage.sentDate))
    guard normalizedHeaderLabels.contains(where: { $0.contains(chatName) }), normalizedBubbleLabel.contains(timeOfDay) else { return false }
    let numbersBesidesTimeOfDay = get_whole_numbers(text: normalizedBubbleLabel.replacingOccurrences(of: timeOfDay, with: " "))
    let minutes = incomingVoiceMessage.durationSeconds / 60
    let seconds = incomingVoiceMessage.durationSeconds % 60
    return (minutes == 0 || numbersBesidesTimeOfDay.contains(minutes)) && (seconds == 0 || numbersBesidesTimeOfDay.contains(seconds))
  }
  if voiceMessagesWithSameChatTimeAndLength.count <= 1 { return voiceMessagesWithSameChatTimeAndLength.first }

  let bubbleNumbers = get_whole_numbers(text: normalizedBubbleLabel)
  let voiceMessagesWithSameDay = voiceMessagesWithSameChatTimeAndLength.filter {
    bubbleNumbers.contains(timeOfDayFormatter.calendar.component(.day, from: $0.sentDate))
  }
  return voiceMessagesWithSameDay.count == 1 ? voiceMessagesWithSameDay[0] : nil
}

/// WhatsApp shows the time the way the Mac is set up, e.g. "16:29" or "4:29 PM".
public func create_whatsapp_time_of_day_formatter() -> DateFormatter {
  let timeOfDayFormatter = DateFormatter()
  timeOfDayFormatter.dateStyle = .none
  timeOfDayFormatter.timeStyle = .short
  return timeOfDayFormatter
}

/// Removes invisible text direction marks and turns every kind of space into a plain one.
private func normalize_whatsapp_label(_ labelText: String) -> String {
  String(
    String.UnicodeScalarView(
      labelText.unicodeScalars
        .filter { $0.properties.generalCategory != .format }
        .map { $0.properties.isWhitespace ? " " : $0 }))
}

private func get_whole_numbers(text: String) -> Set<Int> {
  Set(text.split { !("0"..."9").contains($0) }.compactMap { Int($0) })
}

public enum TranslationCardPlacement: Equatable, Sendable {
  case besideBubble
  case belowBubble
}

/// All frames have their origin at the top left, as macOS reports them for windows of other apps.
public struct TranslationCardLayout: Equatable, Sendable {
  public let placement: TranslationCardPlacement
  public let topLeftCorner: CGPoint
  public let width: CGFloat
}

private let gapBetweenBubbleAndCard: CGFloat = 8
private let minimumCardWidthBesideBubble: CGFloat = 200
private let maximumCardWidth: CGFloat = 320

/// Places the card in the free space right of the bubble, or below the bubble if that space is too narrow.
public func calculate_translation_card_layout(bubbleFrame: CGRect, messageAreaFrame: CGRect) -> TranslationCardLayout {
  let freeWidthBesideBubble = messageAreaFrame.maxX - bubbleFrame.maxX - 2 * gapBetweenBubbleAndCard
  if freeWidthBesideBubble >= minimumCardWidthBesideBubble {
    return TranslationCardLayout(
      placement: .besideBubble,
      topLeftCorner: CGPoint(x: bubbleFrame.maxX + gapBetweenBubbleAndCard, y: bubbleFrame.minY),
      width: min(freeWidthBesideBubble, maximumCardWidth))
  }
  return TranslationCardLayout(
    placement: .belowBubble, topLeftCorner: CGPoint(x: bubbleFrame.minX, y: bubbleFrame.maxY + gapBetweenBubbleAndCard),
    width: min(max(bubbleFrame.width, minimumCardWidthBesideBubble), maximumCardWidth))
}
