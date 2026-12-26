// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "glossbar",
  // TranslationSession answers "notInstalled" in a program built for macOS 26.0, although the language pack is there.
  platforms: [.macOS("26.4")],
  products: [.library(name: "VoiceMessageTranslation", targets: ["VoiceMessageTranslation"])],
  targets: [
    .target(name: "VoiceMessageTranslation", linkerSettings: [.linkedLibrary("sqlite3")]),
    .executableTarget(name: "TranslateVoiceMessageFile", dependencies: ["VoiceMessageTranslation"]),
    .executableTarget(
      name: "GlossBar",
      dependencies: ["VoiceMessageTranslation"],
      swiftSettings: [.defaultIsolation(MainActor.self)]),
    .testTarget(
      name: "VoiceMessageTranslationTests",
      dependencies: ["VoiceMessageTranslation"],
      linkerSettings: [.linkedLibrary("sqlite3")]),
  ]
)
