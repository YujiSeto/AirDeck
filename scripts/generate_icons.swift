#!/usr/bin/env swift
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func renderIcon(size: Int, roundedForMacOS: Bool) -> CGImage {
    let width = size
    let height = size
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue

    guard let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: colorSpace,
        bitmapInfo: bitmapInfo
    ) else {
        fatalError("Failed to create CGContext")
    }

    let s = CGFloat(size)
    // Flip to top-left origin for intuitive layout
    ctx.translateBy(x: 0, y: s)
    ctx.scaleBy(x: 1, y: -1)
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    let inset: CGFloat = roundedForMacOS ? s * 0.098 : 0
    let bgRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius: CGFloat = roundedForMacOS ? bgRect.width * 0.225 : 0

    // Background gradient
    ctx.saveGState()
    if roundedForMacOS {
        let clipPath = CGPath(roundedRect: bgRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
        ctx.addPath(clipPath)
        ctx.clip()
    }

    let colors = [
        CGColor(red: 0.135, green: 0.135, blue: 0.175, alpha: 1.0),
        CGColor(red: 0.035, green: 0.035, blue: 0.048, alpha: 1.0)
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: bgRect.minX, y: bgRect.minY),
            end: CGPoint(x: bgRect.maxX, y: bgRect.maxY),
            options: []
        )
    }

    // Subtle radial top highlight
    let glowColors = [
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.09),
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.0)
    ] as CFArray
    if let radial = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(
            radial,
            startCenter: CGPoint(x: s * 0.5, y: bgRect.minY + bgRect.height * 0.12),
            startRadius: 0,
            endCenter: CGPoint(x: s * 0.5, y: bgRect.minY + bgRect.height * 0.12),
            endRadius: bgRect.width * 0.65,
            options: []
        )
    }
    ctx.restoreGState()

    // Subtle hairline border on macOS squircle
    if roundedForMacOS {
        ctx.saveGState()
        let borderRect = bgRect.insetBy(dx: max(1, s * 0.004), dy: max(1, s * 0.004))
        let borderPath = CGPath(
            roundedRect: borderRect,
            cornerWidth: cornerRadius * 0.98,
            cornerHeight: cornerRadius * 0.98,
            transform: nil
        )
        ctx.addPath(borderPath)
        ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.14))
        ctx.setLineWidth(max(1, s * 0.008))
        ctx.strokePath()
        ctx.restoreGState()
    }

    let u = bgRect.width
    let ox = bgRect.minX
    let oy = bgRect.minY

    // Minimalist rounded trackpad frame
    let padW = u * 0.64
    let padH = u * 0.45
    let padX = ox + (u - padW) * 0.5
    let padY = oy + u * 0.21
    let padRect = CGRect(x: padX, y: padY, width: padW, height: padH)
    let padPath = CGPath(roundedRect: padRect, cornerWidth: u * 0.085, cornerHeight: u * 0.085, transform: nil)

    ctx.saveGState()
    ctx.addPath(padPath)
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.045))
    ctx.fillPath()

    ctx.addPath(padPath)
    ctx.setStrokeColor(CGColor(red: 0.96, green: 0.96, blue: 0.97, alpha: 0.95))
    ctx.setLineWidth(max(1.5, u * 0.042))
    ctx.strokePath()
    ctx.restoreGState()

    // Emerald AirDeck wireless arc inside trackpad
    let centerX = ox + u * 0.5
    let centerY = padY + padH * 0.56
    ctx.saveGState()
    ctx.setStrokeColor(CGColor(red: 0.188, green: 0.820, blue: 0.345, alpha: 1.0))
    ctx.setLineCap(.round)
    ctx.setLineWidth(max(1.2, u * 0.032))
    ctx.addArc(
        center: CGPoint(x: centerX, y: centerY),
        radius: u * 0.115,
        startAngle: -.pi * 0.78,
        endAngle: -.pi * 0.22,
        clockwise: false
    )
    ctx.strokePath()
    ctx.restoreGState()

    // Crisp center cursor dot
    let dotR = u * 0.048
    ctx.saveGState()
    ctx.setFillColor(CGColor(red: 0.97, green: 0.97, blue: 0.98, alpha: 1.0))
    ctx.fillEllipse(in: CGRect(x: centerX - dotR, y: centerY - dotR, width: dotR * 2, height: dotR * 2))
    ctx.restoreGState()

    // Minimalist bottom deck bar
    ctx.saveGState()
    let barY = oy + u * 0.78
    let barHalfW = u * 0.175
    ctx.setStrokeColor(CGColor(red: 0.96, green: 0.96, blue: 0.97, alpha: 0.88))
    ctx.setLineCap(.round)
    ctx.setLineWidth(max(1.5, u * 0.042))
    ctx.move(to: CGPoint(x: centerX - barHalfW, y: barY))
    ctx.addLine(to: CGPoint(x: centerX + barHalfW, y: barY))
    ctx.strokePath()
    ctx.restoreGState()

    return ctx.makeImage()!
}

func savePNG(_ image: CGImage, to url: URL) throws {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        throw NSError(domain: "IconGen", code: 1)
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else {
        throw NSError(domain: "IconGen", code: 2)
    }
}

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)

// 1. iOS 1024x1024 single universal AppIcon
let iosIconDir = root.appendingPathComponent("iOS/Resources/Assets.xcassets/AppIcon.appiconset")
try savePNG(renderIcon(size: 1024, roundedForMacOS: false), to: iosIconDir.appendingPathComponent("AppIcon-1024.png"))

let iosContents = """
{
  "images" : [
    {
      "filename" : "AppIcon-1024.png",
      "idiom" : "universal",
      "platform" : "ios",
      "size" : "1024x1024"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
"""
try iosContents.write(to: iosIconDir.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)

// 2. macOS AppIcon.icns (standard Apple PNG-chunk ICNS container)
let icnsEntries: [(String, Int)] = [
    ("icp4", 16),   // 16x16
    ("ic11", 32),   // 16x16@2x
    ("icp5", 32),   // 32x32
    ("ic12", 64),   // 32x32@2x
    ("ic07", 128),  // 128x128
    ("ic13", 256),  // 128x128@2x
    ("ic08", 256),  // 256x256
    ("ic14", 512),  // 256x256@2x
    ("ic09", 512),  // 512x512
    ("ic10", 1024)  // 512x512@2x
]

func pngBytes(for image: CGImage) throws -> Data {
    let data = NSMutableData()
    guard let dest = CGImageDestinationCreateWithData(data as CFMutableData, UTType.png.identifier as CFString, 1, nil) else {
        throw NSError(domain: "IconGen", code: 3)
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else {
        throw NSError(domain: "IconGen", code: 4)
    }
    return data as Data
}

var body = Data()
for (osType, px) in icnsEntries {
    let png = try pngBytes(for: renderIcon(size: px, roundedForMacOS: true))
    body.append(contentsOf: osType.utf8)
    var chunkLen = UInt32(8 + png.count).bigEndian
    withUnsafeBytes(of: &chunkLen) { body.append(contentsOf: $0) }
    body.append(png)
}

var icnsData = Data("icns".utf8)
var totalLen = UInt32(8 + body.count).bigEndian
withUnsafeBytes(of: &totalLen) { icnsData.append(contentsOf: $0) }
icnsData.append(body)

let icnsOutput = root.appendingPathComponent("macOS/Resources/AppIcon.icns")
try FileManager.default.createDirectory(at: icnsOutput.deletingLastPathComponent(), withIntermediateDirectories: true)
try icnsData.write(to: icnsOutput)

print("Generated macOS AppIcon.icns (\(icnsData.count) bytes) and iOS AppIcon-1024.png successfully.")
