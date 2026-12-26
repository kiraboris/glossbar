import Foundation
import SQLite3

/// One voice message that somebody else sent, as WhatsApp for Mac stores it.
public struct IncomingVoiceMessage: Sendable, Identifiable, Equatable {
  /// ZWAMESSAGE.Z_PK in WhatsApp's ChatStorage.sqlite.
  public let id: Int64
  /// Name of the contact, or of the group if the message came from a group.
  public let chatName: String
  /// Name of the person inside the group. Nil in a chat with one contact.
  public let groupMemberName: String?
  public let sentDate: Date
  public let durationSeconds: Int
  public let audioFileURL: URL
}

public enum IncomingVoiceMessageListError: LocalizedError {
  case chatDatabaseNotReadable(databasePath: String, sqliteMessage: String)

  public var errorDescription: String? {
    switch self {
    case .chatDatabaseNotReadable(let databasePath, let sqliteMessage):
      return "WhatsApp's chat database at \"\(databasePath)\" could not be read: \(sqliteMessage). Expected a readable SQLite file."
    }
  }
}

/// Folder in which WhatsApp for Mac keeps ChatStorage.sqlite and Message/Media.
public let whatsAppSharedFolderURL = FileManager.default.homeDirectoryForCurrentUser
  .appending(path: "Library/Group Containers/group.net.whatsapp.WhatsApp.shared")

/// Newest first. A message whose audio file has not arrived on this Mac yet is left out.
public func fetch_incoming_voice_messages(whatsAppSharedFolderURL: URL, maximumCount: Int) throws -> [IncomingVoiceMessage] {
  let databasePath = whatsAppSharedFolderURL.appending(path: "ChatStorage.sqlite").path
  var databaseConnection: OpaquePointer?
  defer { sqlite3_close(databaseConnection) }
  func create_database_error() -> IncomingVoiceMessageListError {
    .chatDatabaseNotReadable(
      databasePath: databasePath, sqliteMessage: databaseConnection.map { String(cString: sqlite3_errmsg($0)) } ?? "no connection")
  }
  guard sqlite3_open_v2(databasePath, &databaseConnection, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
    throw create_database_error()
  }
  sqlite3_busy_timeout(databaseConnection, 2000)

  // ZMESSAGETYPE 3 is a voice message or an audio file. ZISFROMME 0 is a message from somebody else.
  let incomingVoiceMessageQuery = """
    SELECT message.Z_PK,
           COALESCE(chat.ZPARTNERNAME, chat.ZCONTACTJID, 'Unknown chat'),
           CASE WHEN message.ZGROUPMEMBER IS NULL THEN NULL
                ELSE COALESCE(NULLIF(member.ZCONTACTNAME, ''), pushname.ZPUSHNAME, member.ZMEMBERJID) END,
           message.ZMESSAGEDATE,
           COALESCE(media.ZMOVIEDURATION, 0),
           media.ZMEDIALOCALPATH
    FROM ZWAMESSAGE message
    JOIN ZWAMEDIAITEM media ON media.Z_PK = message.ZMEDIAITEM
    LEFT JOIN ZWACHATSESSION chat ON chat.Z_PK = message.ZCHATSESSION
    LEFT JOIN ZWAGROUPMEMBER member ON member.Z_PK = message.ZGROUPMEMBER
    LEFT JOIN ZWAPROFILEPUSHNAME pushname ON pushname.ZJID = member.ZMEMBERJID
    WHERE message.ZMESSAGETYPE = 3 AND message.ZISFROMME = 0 AND media.ZMEDIALOCALPATH IS NOT NULL
    GROUP BY message.Z_PK
    ORDER BY message.ZMESSAGEDATE DESC
    LIMIT ?
    """
  var preparedQuery: OpaquePointer?
  defer { sqlite3_finalize(preparedQuery) }
  guard sqlite3_prepare_v2(databaseConnection, incomingVoiceMessageQuery, -1, &preparedQuery, nil) == SQLITE_OK else {
    throw create_database_error()
  }
  sqlite3_bind_int64(preparedQuery, 1, Int64(maximumCount))

  var incomingVoiceMessages: [IncomingVoiceMessage] = []
  var stepResult = sqlite3_step(preparedQuery)
  while stepResult == SQLITE_ROW {
    let audioFileURL = whatsAppSharedFolderURL.appending(path: "Message")
      .appending(path: String(cString: sqlite3_column_text(preparedQuery, 5)))
    if FileManager.default.fileExists(atPath: audioFileURL.path) {
      incomingVoiceMessages.append(
        IncomingVoiceMessage(
          id: sqlite3_column_int64(preparedQuery, 0),
          chatName: String(cString: sqlite3_column_text(preparedQuery, 1)),
          groupMemberName: sqlite3_column_text(preparedQuery, 2).map { String(cString: $0) },
          sentDate: Date(timeIntervalSinceReferenceDate: sqlite3_column_double(preparedQuery, 3)),
          durationSeconds: Int(sqlite3_column_int64(preparedQuery, 4)),
          audioFileURL: audioFileURL))
    }
    stepResult = sqlite3_step(preparedQuery)
  }
  guard stepResult == SQLITE_DONE else { throw create_database_error() }
  return incomingVoiceMessages
}
