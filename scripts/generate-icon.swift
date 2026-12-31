#!/usr/bin/env swift
// Generates the native macOS AppIcon.icns for Plugs featuring the
// UK Type G (BS 1363) 3-pin electrical plug studio hardware emblem.

import AppKit
import Foundation

let args = CommandLine.arguments
let outputICNS = args.count > 1 ? args[1] : "AppIcon.icns"

let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("PlugsIcon-\(UUID().uuidString)")
let iconsetDir = tempDir.appendingPathComponent("AppIcon.iconset")
try FileManager.default.createDirectory(at: iconsetDir, withIntermediateDirectories: true)

func renderIcon(size: Int) -> Data? {
    let cgSize = CGSize(width: size, height: size)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext

    let s = CGFloat(size)
    let rect = CGRect(origin: .zero, size: cgSize)
    let inset = rect.insetBy(dx: s * 0.08, dy: s * 0.08)
    let cornerRadius = inset.width * 0.225

    // 1. Matte anodized dark aluminum studio squircle chassis
    let bgPath = CGPath(roundedRect: inset, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
    cg.saveGState()
    cg.addPath(bgPath)
    cg.clip()

    let chassisColors = [
        NSColor(calibratedRed: 0.16, green: 0.16, blue: 0.18, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.10, green: 0.10, blue: 0.115, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.055, green: 0.055, blue: 0.065, alpha: 1.0).cgColor
    ] as CFArray
    let chassisLocations: [CGFloat] = [0.0, 0.5, 1.0]
    if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: chassisColors, locations: chassisLocations) {
        cg.drawLinearGradient(
            gradient,
            start: CGPoint(x: inset.minX, y: inset.maxY),
            end: CGPoint(x: inset.maxX, y: inset.minY),
            options: []
        )
    }

    // Subtle horizontal brushed-metal lines (only visible at >= 64px)
    if size >= 64 {
        cg.setLineWidth(max(0.5, s * 0.0012))
        let step = max(2.0, s * 0.008)
        var y = inset.minY
        while y < inset.maxY {
            cg.setStrokeColor(NSColor.white.withAlphaComponent(0.018).cgColor)
            cg.move(to: CGPoint(x: inset.minX, y: y))
            cg.addLine(to: CGPoint(x: inset.maxX, y: y))
            cg.strokePath()
            y += step
        }
    }
    cg.restoreGState()

    // Chamfered gunmetal bevel highlight
    cg.saveGState()
    cg.addPath(bgPath)
    cg.setStrokeColor(NSColor.white.withAlphaComponent(0.22).cgColor)
    cg.setLineWidth(max(1.2, s * 0.012))
    cg.strokePath()
    cg.restoreGState()

    let innerBevel = inset.insetBy(dx: s * 0.012, dy: s * 0.012)
    let innerPath = CGPath(roundedRect: innerBevel, cornerWidth: cornerRadius * 0.94, cornerHeight: cornerRadius * 0.94, transform: nil)
    cg.addPath(innerPath)
    cg.setStrokeColor(NSColor.black.withAlphaComponent(0.55).cgColor)
    cg.setLineWidth(max(1.0, s * 0.008))
    cg.strokePath()

    // 2. Precision-milled recessed inverted-T UK plug faceplate outline
    let w = inset.width
    let h = inset.height
    let ox = inset.minX
    let oy = inset.minY

    // Note: CoreGraphics origin is bottom-left!
    let topStemW = w * 0.23
    let topStemTop = oy + h * 0.82
    let midShelfY = oy + h * 0.44
    let baseBottom = oy + h * 0.20
    let baseLeft = ox + w * 0.16
    let baseRight = ox + w * 0.84
    let stemLeft = inset.midX - topStemW / 2
    let stemRight = inset.midX + topStemW / 2
    let r = w * 0.045

    let recess = CGMutablePath()
    recess.move(to: CGPoint(x: stemLeft, y: topStemTop - r))
    recess.addArc(tangent1End: CGPoint(x: stemLeft, y: topStemTop), tangent2End: CGPoint(x: stemRight, y: topStemTop), radius: r)
    recess.addArc(tangent1End: CGPoint(x: stemRight, y: topStemTop), tangent2End: CGPoint(x: stemRight, y: midShelfY), radius: r)
    recess.addArc(tangent1End: CGPoint(x: stemRight, y: midShelfY), tangent2End: CGPoint(x: baseRight, y: midShelfY), radius: r)
    recess.addArc(tangent1End: CGPoint(x: baseRight, y: midShelfY), tangent2End: CGPoint(x: baseRight, y: baseBottom), radius: r)
    recess.addArc(tangent1End: CGPoint(x: baseRight, y: baseBottom), tangent2End: CGPoint(x: baseLeft, y: baseBottom), radius: r)
    recess.addArc(tangent1End: CGPoint(x: baseLeft, y: baseBottom), tangent2End: CGPoint(x: baseLeft, y: midShelfY), radius: r)
    recess.addArc(tangent1End: CGPoint(x: baseLeft, y: midShelfY), tangent2End: CGPoint(x: stemLeft, y: midShelfY), radius: r)
    recess.addArc(tangent1End: CGPoint(x: stemLeft, y: midShelfY), tangent2End: CGPoint(x: stemLeft, y: topStemTop), radius: r)
    recess.closeSubpath()

    cg.saveGState()
    cg.addPath(recess)
    cg.setFillColor(NSColor(calibratedRed: 0.075, green: 0.075, blue: 0.088, alpha: 1.0).cgColor)
    cg.fillPath()
    cg.addPath(recess)
    cg.setStrokeColor(NSColor.white.withAlphaComponent(0.11).cgColor)
    cg.setLineWidth(max(1.0, w * 0.009))
    cg.strokePath()
    cg.restoreGState()

    // 3. Authentic UK Type G (BS 1363) 3 rectangular pins
    // Top vertical rectangular Earth pin
    let earthW = w * 0.095
    let earthH = h * 0.175
    let earthRect = CGRect(
        x: inset.midX - earthW / 2,
        y: oy + h * 0.59,
        width: earthW,
        height: earthH
    )

    // Bottom left & right horizontal rectangular Live & Neutral pins
    let pinW = w * 0.155
    let pinH = h * 0.092
    let lowerY = oy + h * 0.275
    let leftPinRect = CGRect(x: ox + w * 0.23, y: lowerY, width: pinW, height: pinH)
    let rightPinRect = CGRect(x: ox + w * 0.77 - pinW, y: lowerY, width: pinW, height: pinH)

    let pinMetalColors = [
        NSColor(calibratedRed: 0.90, green: 0.88, blue: 0.83, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.73, green: 0.71, blue: 0.66, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.52, green: 0.50, blue: 0.46, alpha: 1.0).cgColor
    ] as CFArray
    let pinMetalLocations: [CGFloat] = [0.0, 0.52, 1.0]

    for pinRect in [earthRect, leftPinRect, rightPinRect] {
        // Dark insulated sleeve recess
        let sleeveRect = pinRect.insetBy(dx: -w * 0.022, dy: -w * 0.022)
        let sleevePath = CGPath(roundedRect: sleeveRect, cornerWidth: w * 0.02, cornerHeight: w * 0.02, transform: nil)
        cg.addPath(sleevePath)
        cg.setFillColor(NSColor(calibratedRed: 0.025, green: 0.025, blue: 0.032, alpha: 1.0).cgColor)
        cg.fillPath()

        // Machined metallic rectangular pin
        let pinPath = CGPath(roundedRect: pinRect, cornerWidth: w * 0.012, cornerHeight: w * 0.012, transform: nil)
        cg.saveGState()
        cg.addPath(pinPath)
        cg.clip()
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: pinMetalColors, locations: pinMetalLocations) {
            cg.drawLinearGradient(
                grad,
                start: CGPoint(x: pinRect.minX, y: pinRect.maxY),
                end: CGPoint(x: pinRect.maxX, y: pinRect.minY),
                options: []
            )
        }
        cg.restoreGState()

        // Crisp chamfer highlight on pin edge
        cg.addPath(pinPath)
        cg.setStrokeColor(NSColor.white.withAlphaComponent(0.35).cgColor)
        cg.setLineWidth(max(0.75, w * 0.006))
        cg.strokePath()
    }

    // Subtle slotted hardware screw accents at larger sizes
    if size >= 128 {
        let screwD = w * 0.032
        let screwY = oy + h * 0.435
        for sx in [inset.midX - w * 0.09, inset.midX + w * 0.09] {
            let screwRect = CGRect(x: sx - screwD / 2, y: screwY - screwD / 2, width: screwD, height: screwD)
            cg.setFillColor(NSColor(calibratedRed: 0.14, green: 0.14, blue: 0.16, alpha: 1.0).cgColor)
            cg.fillEllipse(in: screwRect)
            cg.setStrokeColor(NSColor.black.withAlphaComponent(0.75).cgColor)
            cg.setLineWidth(max(1.0, w * 0.005))
            cg.move(to: CGPoint(x: screwRect.minX + screwD * 0.25, y: screwRect.minY + screwD * 0.25))
            cg.addLine(to: CGPoint(x: screwRect.maxX - screwD * 0.25, y: screwRect.maxY - screwD * 0.25))
            cg.strokePath()
        }
    }

    // 4. Warm studio amber-red hardware power LED in top-right corner
    let ledSize = w * 0.048
    let ledCenter = CGPoint(x: inset.maxX - w * 0.16, y: inset.maxY - h * 0.16)
    let glowRect = CGRect(x: ledCenter.x - ledSize * 1.4, y: ledCenter.y - ledSize * 1.4, width: ledSize * 2.8, height: ledSize * 2.8)
    let glowColors = [
        NSColor(calibratedRed: 1.0, green: 0.30, blue: 0.18, alpha: 0.65).cgColor,
        NSColor(calibratedRed: 1.0, green: 0.23, blue: 0.18, alpha: 0.0).cgColor
    ] as CFArray
    if let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: glowColors, locations: [0.0, 1.0]) {
        cg.drawRadialGradient(
            glow,
            startCenter: ledCenter,
            startRadius: 0,
            endCenter: ledCenter,
            endRadius: glowRect.width / 2,
            options: []
        )
    }

    let ledRect = CGRect(x: ledCenter.x - ledSize / 2, y: ledCenter.y - ledSize / 2, width: ledSize, height: ledSize)
    cg.setFillColor(NSColor(calibratedRed: 1.0, green: 0.36, blue: 0.22, alpha: 1.0).cgColor)
    cg.fillEllipse(in: ledRect)

    let ledCore = ledRect.insetBy(dx: ledSize * 0.26, dy: ledSize * 0.26)
    cg.setFillColor(NSColor(calibratedRed: 1.0, green: 0.82, blue: 0.65, alpha: 0.95).cgColor)
    cg.fillEllipse(in: ledCore)

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let sizes: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, px) in sizes {
    guard let png = renderIcon(size: px) else {
        fputs("Failed to render \(filename)\n", stderr)
        exit(1)
    }
    try png.write(to: iconsetDir.appendingPathComponent(filename))
}

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconsetDir.path, "-o", outputICNS]
try process.run()
process.waitUntilExit()

try? FileManager.default.removeItem(at: tempDir)

if process.terminationStatus != 0 {
    fputs("iconutil failed with status \(process.terminationStatus)\n", stderr)
    exit(process.terminationStatus)
}

print("Generated \(outputICNS)")
