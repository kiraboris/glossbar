import SwiftUI
import VoiceMessageTranslation

struct VoiceMessagePanelView: View {
  let voiceMessagePanelState: VoiceMessagePanelState

  var body: some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 10) {
        if let voiceMessageListErrorText = voiceMessagePanelState.voiceMessageListErrorText {
          VoiceMessageListErrorView(errorText: voiceMessageListErrorText)
        } else if voiceMessagePanelState.incomingVoiceMessages.isEmpty {
          Text("No incoming voice messages on this Mac yet.").foregroundStyle(.secondary)
        }
        ForEach(voiceMessagePanelState.incomingVoiceMessages) { incomingVoiceMessage in
          IncomingVoiceMessageRowView(
            incomingVoiceMessage: incomingVoiceMessage,
            translationProgress: voiceMessagePanelState.translationProgressByVoiceMessageID[incomingVoiceMessage.id]
          ) {
            Task { await voiceMessagePanelState.translate_incoming_voice_message(incomingVoiceMessage) }
          }
        }
      }
      .padding(12)
    }
    .frame(minWidth: 300, minHeight: 200)
  }
}

struct VoiceMessageListErrorView: View {
  let errorText: String

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text("WhatsApp's voice messages can't be read").font(.headline)
      Text("Allow this app under System Settings > Privacy & Security > Full Disk Access, then reopen it.")
      Text(errorText).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
    }
  }
}

struct IncomingVoiceMessageRowView: View {
  let incomingVoiceMessage: IncomingVoiceMessage
  let translationProgress: VoiceMessageTranslationProgress?
  let onTranslateClicked: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(alignment: .firstTextBaseline) {
        VStack(alignment: .leading, spacing: 2) {
          Text(incomingVoiceMessage.chatName).font(.headline).lineLimit(1)
          if let groupMemberName = incomingVoiceMessage.groupMemberName {
            Text(groupMemberName).font(.subheadline).lineLimit(1)
          }
          Text("\(incomingVoiceMessage.sentDate.formatted(date: .abbreviated, time: .shortened)), \(incomingVoiceMessage.durationSeconds) s")
            .font(.caption).foregroundStyle(.secondary)
        }
        Spacer()
        switch translationProgress {
        case nil: Button("Translate", action: onTranslateClicked)
        case .failed: Button("Try again", action: onTranslateClicked)
        case .translating: ProgressView().controlSize(.small)
        case .translated: EmptyView()
        }
      }
      switch translationProgress {
      case .translated(let englishTranslation):
        Text(englishTranslation.englishText).textSelection(.enabled)
        if englishTranslation.spokenLanguage != .english {
          Text(englishTranslation.transcriptText).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
        }
      case .failed(let errorText):
        Text(errorText).font(.callout).foregroundStyle(.red).textSelection(.enabled)
      case .translating, nil:
        EmptyView()
      }
    }
    .padding(10)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
  }
}
