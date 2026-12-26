import AppKit
import SwiftUI
import VoiceMessageTranslation

/// Shows a Translate button, and later the English text, beside every incoming voice message bubble in the WhatsApp window.
/// Every bubble gets a small window of its own, so clicks anywhere else still reach WhatsApp.
final class VoiceMessageBubbleOverlay {
  private let voiceMessagePanelState: VoiceMessagePanelState
  private var overlayWindowByVoiceMessageID: [Int64: NSPanel] = [:]
  private var closedTranslationCardVoiceMessageIDs: Set<Int64> = []
  private var lastScrollOrDragDate = Date.distantPast
  private var lastMouseClickDate = Date.distantPast
  private var lastWindowReadDate = Date.distantPast
  /// Nil after scrolling, dragging or leaving WhatsApp, because the places of the bubbles are unknown then.
  private var lastReadWindowContent: WhatsAppWindowContent?
  private var mouseMonitor: Any?
  private var lastLoggedOverlaySummary = ""

  init(voiceMessagePanelState: VoiceMessagePanelState) {
    self.voiceMessagePanelState = voiceMessagePanelState
  }

  func follow_whatsapp_window() async {
    // Buttons can't move in step with WhatsApp's scrolling, so they disappear until the scrolling ends.
    mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.scrollWheel, .leftMouseDragged, .leftMouseUp]) { [weak self] mouseEvent in
      let isClick = mouseEvent.type == .leftMouseUp
      MainActor.assumeIsolated {
        guard let self else { return }
        if isClick {
          self.lastMouseClickDate = Date()
        } else {
          self.lastScrollOrDragDate = Date()
          self.lastReadWindowContent = nil
          self.hide_all_overlay_windows()
        }
      }
    }
    while !Task.isCancelled {
      await update_overlay_windows()
      try? await Task.sleep(for: .milliseconds(200))
    }
  }

  private func update_overlay_windows() async {
    guard let frontmostApplication = NSWorkspace.shared.frontmostApplication, frontmostApplication.bundleIdentifier == whatsAppBundleIdentifier else {
      lastReadWindowContent = nil
      return hide_all_overlay_windows()
    }
    guard Date().timeIntervalSince(lastScrollOrDragDate) > 0.25 else { return }
    if is_window_read_due() {
      let readStartDate = Date()
      lastWindowReadDate = readStartDate
      let whatsAppProcessIdentifier = frontmostApplication.processIdentifier
      let whatsAppWindowContent = await Task.detached { read_whatsapp_window_content(whatsAppProcessIdentifier: whatsAppProcessIdentifier) }.value
      guard lastScrollOrDragDate < readStartDate else { return }
      lastReadWindowContent = whatsAppWindowContent
    }
    guard let lastReadWindowContent else { return hide_all_overlay_windows() }
    place_overlay_windows(whatsAppWindowContent: lastReadWindowContent)
  }

  /// Every read costs WhatsApp processor time. A click can open another chat, so the window is read often for 1 second after it.
  private func is_window_read_due() -> Bool {
    let secondsSinceWindowRead = Date().timeIntervalSince(lastWindowReadDate)
    return lastReadWindowContent == nil || Date().timeIntervalSince(lastMouseClickDate) < 1 || secondsSinceWindowRead > 1.5
  }

  private func place_overlay_windows(whatsAppWindowContent: WhatsAppWindowContent) {
    var shownVoiceMessageIDs: Set<Int64> = []
    for voiceMessageBubble in whatsAppWindowContent.voiceMessageBubbles {
      guard
        let incomingVoiceMessage = find_incoming_voice_message_for_bubble(
          bubbleLabelText: voiceMessageBubble.labelText, openChatHeaderLabelTexts: whatsAppWindowContent.openChatHeaderLabelTexts,
          incomingVoiceMessages: voiceMessagePanelState.incomingVoiceMessages),
        show_overlay_window(incomingVoiceMessage: incomingVoiceMessage, bubbleFrame: voiceMessageBubble.frame, windowFrame: whatsAppWindowContent.windowFrame)
      else { continue }
      shownVoiceMessageIDs.insert(incomingVoiceMessage.id)
    }
    for (voiceMessageID, overlayWindow) in overlayWindowByVoiceMessageID where !shownVoiceMessageIDs.contains(voiceMessageID) {
      overlayWindow.orderOut(nil)
    }
    let overlaySummary = "\(whatsAppWindowContent.voiceMessageBubbles.count) voice message bubbles on screen, \(shownVoiceMessageIDs.count) with button"
    if overlaySummary != lastLoggedOverlaySummary {
      lastLoggedOverlaySummary = overlaySummary
      write_glossbar_log_line("overlay: \(overlaySummary)")
    }
  }

  private func hide_all_overlay_windows() {
    for overlayWindow in overlayWindowByVoiceMessageID.values where overlayWindow.isVisible { overlayWindow.orderOut(nil) }
  }

  /// Returns false if the bubble is scrolled so far out of the message area that a button would cover WhatsApp's own bars.
  private func show_overlay_window(incomingVoiceMessage: IncomingVoiceMessage, bubbleFrame: CGRect, windowFrame: CGRect) -> Bool {
    let messageAreaFrame = CGRect(
      x: windowFrame.minX, y: windowFrame.minY + whatsAppTopBarHeight, width: windowFrame.width,
      height: windowFrame.height - whatsAppTopBarHeight - whatsAppMessageInputBarHeight)
    let isTranslationCardOpen =
      voiceMessagePanelState.translationProgressByVoiceMessageID[incomingVoiceMessage.id] != nil
      && !closedTranslationCardVoiceMessageIDs.contains(incomingVoiceMessage.id)
    let cardLayout = calculate_translation_card_layout(bubbleFrame: bubbleFrame, messageAreaFrame: messageAreaFrame)

    let overlayView = VoiceMessageBubbleOverlayView(
      translationProgress: isTranslationCardOpen ? voiceMessagePanelState.translationProgressByVoiceMessageID[incomingVoiceMessage.id] : nil,
      cardWidth: cardLayout.width,
      onTranslateClicked: { [weak self] in self?.translate_or_reopen(incomingVoiceMessage) },
      onCloseClicked: { [weak self] in self?.closedTranslationCardVoiceMessageIDs.insert(incomingVoiceMessage.id) })
    let overlayWindow = overlayWindowByVoiceMessageID[incomingVoiceMessage.id] ?? create_overlay_window()
    overlayWindowByVoiceMessageID[incomingVoiceMessage.id] = overlayWindow
    let overlayHostingView = overlayWindow.contentView as! NSHostingView<VoiceMessageBubbleOverlayView>
    overlayHostingView.rootView = overlayView
    let overlaySize = overlayHostingView.fittingSize

    var topLeftCorner = cardLayout.topLeftCorner
    if !isTranslationCardOpen {
      topLeftCorner = CGPoint(x: bubbleFrame.maxX + 8, y: bubbleFrame.midY - overlaySize.height / 2)
    }
    guard bubbleFrame.midY > messageAreaFrame.minY, bubbleFrame.midY < messageAreaFrame.maxY else { return false }
    topLeftCorner.y = max(messageAreaFrame.minY, min(topLeftCorner.y, messageAreaFrame.maxY - overlaySize.height))

    // NSWindow counts from the bottom of the main screen, Accessibility from its top.
    let mainScreenHeight = NSScreen.screens[0].frame.height
    let overlayFrame = NSRect(
      x: topLeftCorner.x, y: mainScreenHeight - topLeftCorner.y - overlaySize.height, width: overlaySize.width, height: overlaySize.height)
    if overlayWindow.frame != overlayFrame { overlayWindow.setFrame(overlayFrame, display: true) }
    if !overlayWindow.isVisible { overlayWindow.orderFrontRegardless() }
    return true
  }

  private func translate_or_reopen(_ incomingVoiceMessage: IncomingVoiceMessage) {
    closedTranslationCardVoiceMessageIDs.remove(incomingVoiceMessage.id)
    if case .translated = voiceMessagePanelState.translationProgressByVoiceMessageID[incomingVoiceMessage.id] { return }
    Task { await voiceMessagePanelState.translate_incoming_voice_message(incomingVoiceMessage) }
  }

  private func create_overlay_window() -> NSPanel {
    let overlayWindow = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    overlayWindow.contentView = NSHostingView(
      rootView: VoiceMessageBubbleOverlayView(translationProgress: nil, cardWidth: 0, onTranslateClicked: {}, onCloseClicked: {}))
    overlayWindow.level = .floating
    overlayWindow.backgroundColor = .clear
    overlayWindow.isOpaque = false
    overlayWindow.hasShadow = false
    overlayWindow.hidesOnDeactivate = false
    overlayWindow.isReleasedWhenClosed = false
    overlayWindow.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    return overlayWindow
  }
}

/// Looks like a WhatsApp message bubble, so it reads as part of the chat.
struct VoiceMessageBubbleOverlayView: View {
  let translationProgress: VoiceMessageTranslationProgress?
  let cardWidth: CGFloat
  let onTranslateClicked: () -> Void
  let onCloseClicked: () -> Void
  @Environment(\.colorScheme) private var colorScheme

  private var bubbleColor: Color { colorScheme == .dark ? Color(red: 0.14, green: 0.15, blue: 0.15) : .white }

  var body: some View {
    if let translationProgress {
      HStack(alignment: .top, spacing: 8) {
        VStack(alignment: .leading, spacing: 4) {
          switch translationProgress {
          case .translating:
            HStack(spacing: 6) {
              ProgressView().controlSize(.small)
              Text("Translating…").foregroundStyle(.secondary)
            }
          case .translated(let englishTranslation):
            Text(englishTranslation.englishText).textSelection(.enabled)
            if englishTranslation.spokenLanguage != .english {
              Text(englishTranslation.transcriptText).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
            }
          case .failed(let errorText):
            Text(errorText).foregroundStyle(.red)
            Button("Try again", action: onTranslateClicked).controlSize(.small)
          }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        Button(action: onCloseClicked) { Image(systemName: "xmark").font(.caption2) }
          .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel("Close translation")
      }
      .padding(.horizontal, 10)
      .padding(.vertical, 8)
      .frame(width: cardWidth)
      .background(bubbleColor, in: RoundedRectangle(cornerRadius: 12))
      .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.primary.opacity(0.1)))
    } else {
      Button(action: onTranslateClicked) {
        Label("Translate", systemImage: "translate").font(.callout).padding(.horizontal, 10).padding(.vertical, 5)
          .background(bubbleColor, in: Capsule())
          .overlay(Capsule().strokeBorder(.primary.opacity(0.1)))
          .contentShape(Capsule())
      }
      .buttonStyle(.plain)
      .fixedSize()
    }
  }
}
