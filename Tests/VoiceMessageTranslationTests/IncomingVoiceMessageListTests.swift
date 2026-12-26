import Foundation
import SQLite3
import Testing

@testable import VoiceMessageTranslation

/// Builds a folder like WhatsApp's own, with the tables and columns the voice message list reads.
private func create_whatsapp_shared_folder_fixture(sqlInsertStatements: String, audioFilePaths: [String]) throws -> URL {
  let fixtureFolderURL = FileManager.default.temporaryDirectory.appending(path: "whatsapp-fixture-\(UUID().uuidString)")
  for audioFilePath in audioFilePaths {
    let audioFileURL = fixtureFolderURL.appending(path: "Message").appending(path: audioFilePath)
    try FileManager.default.createDirectory(at: audioFileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data("audio".utf8).write(to: audioFileURL)
  }
  var databaseConnection: OpaquePointer?
  defer { sqlite3_close(databaseConnection) }
  try #require(sqlite3_open(fixtureFolderURL.appending(path: "ChatStorage.sqlite").path, &databaseConnection) == SQLITE_OK)
  let createTablesStatement = """
    CREATE TABLE ZWAMESSAGE (Z_PK INTEGER PRIMARY KEY, ZMESSAGETYPE INTEGER, ZISFROMME INTEGER, ZMESSAGEDATE TIMESTAMP,
      ZCHATSESSION INTEGER, ZGROUPMEMBER INTEGER, ZMEDIAITEM INTEGER);
    CREATE TABLE ZWAMEDIAITEM (Z_PK INTEGER PRIMARY KEY, ZMESSAGE INTEGER, ZMOVIEDURATION INTEGER, ZMEDIALOCALPATH VARCHAR);
    CREATE TABLE ZWACHATSESSION (Z_PK INTEGER PRIMARY KEY, ZPARTNERNAME VARCHAR, ZCONTACTJID VARCHAR);
    CREATE TABLE ZWAGROUPMEMBER (Z_PK INTEGER PRIMARY KEY, ZCONTACTNAME VARCHAR, ZMEMBERJID VARCHAR);
    CREATE TABLE ZWAPROFILEPUSHNAME (Z_PK INTEGER PRIMARY KEY, ZJID VARCHAR, ZPUSHNAME VARCHAR);
    INSERT INTO ZWACHATSESSION VALUES (1, 'Restaurant', 'r@s'), (2, 'Family group', 'f@g');
    INSERT INTO ZWAGROUPMEMBER VALUES (1, NULL, 'mei@s');
    INSERT INTO ZWAPROFILEPUSHNAME VALUES (1, 'mei@s', 'Mei');
    """
  try #require(sqlite3_exec(databaseConnection, createTablesStatement + sqlInsertStatements, nil, nil, nil) == SQLITE_OK)
  return fixtureFolderURL
}

@Test func voice_message_list_holds_only_incoming_voice_messages_with_audio_file_newest_first() throws {
  let fixtureFolderURL = try create_whatsapp_shared_folder_fixture(
    sqlInsertStatements: """
      INSERT INTO ZWAMESSAGE VALUES (1, 3, 0, 100, 1, NULL, 1), (2, 3, 0, 200, 2, 1, 2), (3, 3, 1, 300, 1, NULL, 3),
        (4, 1, 0, 400, 1, NULL, 4), (5, 3, 0, 500, 1, NULL, 5);
      INSERT INTO ZWAMEDIAITEM VALUES (1, 1, 8, 'Media/first.opus'), (2, 2, 12, 'Media/group.opus'), (3, 3, 9, 'Media/own.opus'),
        (4, 4, 0, 'Media/photo.jpg'), (5, 5, 7, 'Media/not_arrived.opus');
      """,
    audioFilePaths: ["Media/first.opus", "Media/group.opus", "Media/own.opus", "Media/photo.jpg"])
  let incomingVoiceMessages = try fetch_incoming_voice_messages(whatsAppSharedFolderURL: fixtureFolderURL, maximumCount: 30)

  #expect(incomingVoiceMessages.map(\.id) == [2, 1])
  #expect(incomingVoiceMessages.map(\.chatName) == ["Family group", "Restaurant"])
  #expect(incomingVoiceMessages.map(\.groupMemberName) == ["Mei", nil])
  #expect(incomingVoiceMessages.map(\.durationSeconds) == [12, 8])
  #expect(incomingVoiceMessages[1].sentDate == Date(timeIntervalSinceReferenceDate: 100))
}

@Test func missing_chat_database_is_reported_with_its_path() {
  let missingFolderURL = URL(fileURLWithPath: "/nonexistent-whatsapp-folder")
  let thrownError = #expect(throws: IncomingVoiceMessageListError.self) {
    try fetch_incoming_voice_messages(whatsAppSharedFolderURL: missingFolderURL, maximumCount: 30)
  }
  #expect(thrownError?.localizedDescription.contains("/nonexistent-whatsapp-folder/ChatStorage.sqlite") == true)
}
