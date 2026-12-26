import AppKit

// Draws the GlossBar app icon: a speech bubble with a sound wave that turns into the letter A.
// Run from the repo root: swift scripts/make-icon.swift
// Writes Resources/AppIcon.icns, Resources/Assets.car (macOS 26 reads this one, needs Xcode's actool) and docs/icon.png.
let iconBuildFolderURL = FileManager.default.temporaryDirectory.appending(path: "glossbar-icon-\(UUID().uuidString)")
let iconsetFolderURL = iconBuildFolderURL.appending(path: "AppIcon.iconset")
let assetCatalogFolderURL = iconBuildFolderURL.appending(path: "Assets.xcassets")
let appIconSetFolderURL = assetCatalogFolderURL.appending(path: "AppIcon.appiconset")
try FileManager.default.createDirectory(at: iconsetFolderURL, withIntermediateDirectories: true)
try FileManager.default.createDirectory(at: appIconSetFolderURL, withIntermediateDirectories: true)

func draw_app_icon_on_1024_canvas() {
  let tilePath = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
  NSGradient(
    starting: NSColor(srgbRed: 0.19, green: 0.21, blue: 0.31, alpha: 1), ending: NSColor(srgbRed: 0.08, green: 0.09, blue: 0.15, alpha: 1))!
    .draw(in: tilePath, angle: -90)

  let speechBubblePath = NSBezierPath(roundedRect: NSRect(x: 214, y: 356, width: 596, height: 400), xRadius: 110, yRadius: 110)
  let speechBubbleTailPath = NSBezierPath()
  speechBubbleTailPath.move(to: NSPoint(x: 300, y: 400))
  speechBubbleTailPath.line(to: NSPoint(x: 290, y: 248))
  speechBubbleTailPath.line(to: NSPoint(x: 450, y: 370))
  speechBubbleTailPath.close()
  NSColor.white.setFill()
  speechBubblePath.fill()
  speechBubbleTailPath.fill()

  let soundWaveGradient = NSGradient(
    starting: NSColor(srgbRed: 1.0, green: 0.62, blue: 0.18, alpha: 1), ending: NSColor(srgbRed: 0.93, green: 0.22, blue: 0.16, alpha: 1))!
  for (barIndex, barHeight) in [90.0, 190, 260, 150].enumerated() {
    let barRect = NSRect(x: 288 + Double(barIndex) * 58, y: 556 - barHeight / 2, width: 34, height: barHeight)
    soundWaveGradient.draw(in: NSBezierPath(roundedRect: barRect, xRadius: 17, yRadius: 17), angle: -90)
  }

  // The letter is a drawn shape, because Apple's font license does not cover app icons.
  let letterPath = NSBezierPath()
  letterPath.move(to: NSPoint(x: 556, y: 462))
  letterPath.line(to: NSPoint(x: 640, y: 650))
  letterPath.line(to: NSPoint(x: 724, y: 462))
  letterPath.move(to: NSPoint(x: 588, y: 524))
  letterPath.line(to: NSPoint(x: 692, y: 524))
  letterPath.lineWidth = 46
  letterPath.lineCapStyle = .round
  letterPath.lineJoinStyle = .round
  NSColor(srgbRed: 0.12, green: 0.13, blue: 0.21, alpha: 1).setStroke()
  letterPath.stroke()
}

func create_app_icon_png(iconPixelSize: Int) -> Data {
  let iconBitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: iconPixelSize, pixelsHigh: iconPixelSize, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  let iconContext = NSGraphicsContext(bitmapImageRep: iconBitmap)!
  NSGraphicsContext.current = iconContext
  iconContext.cgContext.scaleBy(x: CGFloat(iconPixelSize) / 1024, y: CGFloat(iconPixelSize) / 1024)
  draw_app_icon_on_1024_canvas()
  return iconBitmap.representation(using: .png, properties: [:])!
}

func run_xcode_tool(_ toolArguments: [String]) throws {
  let xcodeTool = try Process.run(URL(fileURLWithPath: "/usr/bin/xcrun"), arguments: toolArguments)
  xcodeTool.waitUntilExit()
  guard xcodeTool.terminationStatus == 0 else { fatalError("xcrun \(toolArguments[0]) ended with status \(xcodeTool.terminationStatus), expected 0") }
}

var assetCatalogImageEntries: [[String: String]] = []
for iconPointSize in [16, 32, 128, 256, 512] {
  for pixelScale in [1, 2] {
    let iconPNG = create_app_icon_png(iconPixelSize: iconPointSize * pixelScale)
    let iconFileName = "icon_\(iconPointSize)x\(iconPointSize)\(pixelScale == 2 ? "@2x" : "").png"
    try iconPNG.write(to: iconsetFolderURL.appending(path: iconFileName))
    try iconPNG.write(to: appIconSetFolderURL.appending(path: iconFileName))
    assetCatalogImageEntries.append([
      "filename": iconFileName, "idiom": "mac", "scale": "\(pixelScale)x", "size": "\(iconPointSize)x\(iconPointSize)",
    ])
  }
}
let assetCatalogInfo: [String: Any] = ["author": "xcode", "version": 1]
try JSONSerialization.data(withJSONObject: ["info": assetCatalogInfo]).write(to: assetCatalogFolderURL.appending(path: "Contents.json"))
try JSONSerialization.data(withJSONObject: ["images": assetCatalogImageEntries, "info": assetCatalogInfo])
  .write(to: appIconSetFolderURL.appending(path: "Contents.json"))

try run_xcode_tool(["iconutil", "--convert", "icns", "--output", "Resources/AppIcon.icns", iconsetFolderURL.path])
try run_xcode_tool([
  "actool", assetCatalogFolderURL.path, "--compile", iconBuildFolderURL.path, "--platform", "macosx", "--minimum-deployment-target", "26.4", "--app-icon",
  "AppIcon", "--output-partial-info-plist", iconBuildFolderURL.appending(path: "partial.plist").path, "--errors", "--warnings",
])
try Data(contentsOf: iconBuildFolderURL.appending(path: "Assets.car")).write(to: URL(fileURLWithPath: "Resources/Assets.car"))
try create_app_icon_png(iconPixelSize: 1024).write(to: URL(fileURLWithPath: "docs/icon.png"))
