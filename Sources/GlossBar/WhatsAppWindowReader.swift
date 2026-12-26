import AppKit
import ApplicationServices

let whatsAppBundleIdentifier = "net.whatsapp.WhatsApp"

/// One labelled element of the WhatsApp window. The frame has its origin at the top left of the main screen.
nonisolated struct WhatsAppWindowElement: Sendable {
  let labelText: String
  let frame: CGRect
}

nonisolated struct WhatsAppWindowContent: Sendable {
  let windowFrame: CGRect
  let voiceMessageBubbles: [WhatsAppWindowElement]
  /// Labels in the top bar of the window. One of them holds the name of the open chat.
  let openChatHeaderLabelTexts: [String]
}

/// Height of WhatsApp's top bar with the chat name, measured in version 26.46.74.
nonisolated let whatsAppTopBarHeight: CGFloat = 62
/// Height of WhatsApp's bar for writing a message, measured in version 26.46.74.
nonisolated let whatsAppMessageInputBarHeight: CGFloat = 54

/// Reads WhatsApp's front window through the macOS Accessibility interface. Reads only WhatsApp and presses nothing.
/// Returns nil without Accessibility permission, without an open window, or while a WhatsApp dialog covers the chat.
nonisolated func read_whatsapp_window_content(whatsAppProcessIdentifier: pid_t) -> WhatsAppWindowContent? {
  let whatsAppApplicationElement = AXUIElementCreateApplication(whatsAppProcessIdentifier)
  AXUIElementSetMessagingTimeout(whatsAppApplicationElement, 0.5)
  var focusedWindowReference: CFTypeRef?
  guard AXUIElementCopyAttributeValue(whatsAppApplicationElement, kAXFocusedWindowAttribute as CFString, &focusedWindowReference) == .success,
    let focusedWindowReference, CFGetTypeID(focusedWindowReference) == AXUIElementGetTypeID()
  else { return nil }
  let focusedWindowElement = focusedWindowReference as! AXUIElement
  guard let windowAttributes = read_accessibility_attributes(of: focusedWindowElement), windowAttributes.role == kAXWindowRole else { return nil }

  var voiceMessageBubbles: [WhatsAppWindowElement] = []
  var openChatHeaderLabelTexts: [String] = []
  var elementsToVisit = windowAttributes.children
  var visitedElementCount = 0
  while let visitedElement = elementsToVisit.popLast(), visitedElementCount < 5000 {
    visitedElementCount += 1
    guard let attributes = read_accessibility_attributes(of: visitedElement) else { continue }
    if attributes.role == kAXSheetRole { return nil }
    elementsToVisit.append(contentsOf: attributes.children)
    if attributes.labelText.isEmpty { continue }
    if attributes.frame.maxY <= windowAttributes.frame.minY + whatsAppTopBarHeight {
      openChatHeaderLabelTexts.append(attributes.labelText)
    } else if attributes.role == kAXStaticTextRole, attributes.labelText.localizedCaseInsensitiveContains("voice message") {
      voiceMessageBubbles.append(WhatsAppWindowElement(labelText: attributes.labelText, frame: attributes.frame))
    }
  }
  return WhatsAppWindowContent(
    windowFrame: windowAttributes.frame, voiceMessageBubbles: voiceMessageBubbles, openChatHeaderLabelTexts: openChatHeaderLabelTexts)
}

private nonisolated struct AccessibilityAttributes {
  var role = ""
  var labelText = ""
  var frame = CGRect.zero
  var children: [AXUIElement] = []
}

private nonisolated func read_accessibility_attributes(of element: AXUIElement) -> AccessibilityAttributes? {
  let attributeNames = [
    kAXRoleAttribute, kAXDescriptionAttribute, kAXTitleAttribute, kAXValueAttribute, kAXPositionAttribute, kAXSizeAttribute, kAXChildrenAttribute,
  ]
  var attributeValuesReference: CFArray?
  guard AXUIElementCopyMultipleAttributeValues(element, attributeNames as CFArray, [], &attributeValuesReference) == .success,
    let attributeValues = attributeValuesReference as? [AnyObject], attributeValues.count == attributeNames.count
  else { return nil }

  var attributes = AccessibilityAttributes()
  attributes.role = attributeValues[0] as? String ?? ""
  attributes.labelText = attributeValues[1...3].compactMap { $0 as? String }.filter { !$0.isEmpty }.joined(separator: ", ")
  if CFGetTypeID(attributeValues[4]) == AXValueGetTypeID() { AXValueGetValue(attributeValues[4] as! AXValue, .cgPoint, &attributes.frame.origin) }
  if CFGetTypeID(attributeValues[5]) == AXValueGetTypeID() { AXValueGetValue(attributeValues[5] as! AXValue, .cgSize, &attributes.frame.size) }
  attributes.children = attributeValues[6] as? [AXUIElement] ?? []
  return attributes
}
