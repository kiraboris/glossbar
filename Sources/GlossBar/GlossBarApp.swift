import AppKit
import SwiftUI
import VoiceMessageTranslation

@main
final class GlossBarApp: NSObject, NSApplicationDelegate {
  private let voiceMessagePanelState = VoiceMessagePanelState()
  private lazy var voiceMessageBubbleOverlay = VoiceMessageBubbleOverlay(voiceMessagePanelState: voiceMessagePanelState)
  private let voiceMessagePanel = NSPanel(
    contentRect: NSRect(x: 0, y: 0, width: 340, height: 480),
    styleMask: [.titled, .closable, .resizable, .nonactivatingPanel, .utilityWindow],
    backing: .buffered, defer: false)
  private let menuBarItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

  static func main() {
    let glossBarApp = GlossBarApp()
    NSApplication.shared.delegate = glossBarApp
    NSApplication.shared.setActivationPolicy(.accessory)
    withExtendedLifetime(glossBarApp) { NSApplication.shared.run() }
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    write_glossbar_log_line("panel started")
    voiceMessagePanel.title = "Voice messages in English"
    voiceMessagePanel.isFloatingPanel = true
    voiceMessagePanel.hidesOnDeactivate = false
    voiceMessagePanel.isReleasedWhenClosed = false
    let voiceMessagePanelView = NSHostingView(rootView: VoiceMessagePanelView(voiceMessagePanelState: voiceMessagePanelState))
    voiceMessagePanelView.sizingOptions = [.minSize]
    voiceMessagePanel.contentView = voiceMessagePanelView
    if !voiceMessagePanel.setFrameUsingName("VoiceMessagePanel") { voiceMessagePanel.center() }
    voiceMessagePanel.setFrameAutosaveName("VoiceMessagePanel")

    menuBarItem.button?.image = NSImage(systemSymbolName: "waveform.badge.magnifyingglass", accessibilityDescription: "Voice messages in English")
    let menuBarMenu = NSMenu()
    menuBarMenu.addItem(withTitle: "Show Voice Messages", action: #selector(show_voice_message_panel), keyEquivalent: "").target = self
    menuBarMenu.addItem(.separator())
    menuBarMenu.addItem(withTitle: "Quit GlossBar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    menuBarItem.menu = menuBarMenu

    // Shows macOS' own question about the Accessibility permission if it is not granted yet.
    let isAccessibilityPermissionGranted = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    write_glossbar_log_line("accessibility permission granted: \(isAccessibilityPermissionGranted)")
    Task { await voiceMessagePanelState.watch_incoming_voice_messages() }
    Task { await voiceMessageBubbleOverlay.follow_whatsapp_window() }
  }

  /// Opening the app again from the app list shows the panel, because the app has no Dock icon.
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
    show_voice_message_panel()
    return false
  }

  @objc private func show_voice_message_panel() {
    voiceMessagePanel.orderFrontRegardless()
  }
}
