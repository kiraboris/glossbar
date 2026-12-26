import Foundation

public let glossBarLogFileURL = FileManager.default.homeDirectoryForCurrentUser
  .appending(path: "Library/Logs/GlossBar.log")

/// Callers pass no names and no message text, because the log is plain text on disk.
public func write_glossbar_log_line(_ logText: String) {
  let logLine = Data("\(Date().formatted(.iso8601)) \(logText)\n".utf8)
  try? FileManager.default.createDirectory(at: glossBarLogFileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
  if let logFile = try? FileHandle(forWritingTo: glossBarLogFileURL) {
    defer { try? logFile.close() }
    _ = try? logFile.seekToEnd()
    try? logFile.write(contentsOf: logLine)
  } else {
    try? logLine.write(to: glossBarLogFileURL)
  }
}
