// Renders Resources/AppIcon.icns. Run: swift scripts/make-icon.swift
import AppKit

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

func gradient(_ colors: [CGColor]) -> CGGradient {
    CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray, locations: nil)!
}

/// Vertical capsule slider sitting on a trackpad edge, filled from the bottom.
func edgeBar(_ ctx: CGContext, x: CGFloat, bottom: CGFloat, top: CGFloat, width: CGFloat, fill: CGFloat, colors: [CGColor], glow: CGColor, knob: Bool) {
    let track = CGRect(x: x, y: bottom, width: width, height: top - bottom)
    let trackPath = CGPath(roundedRect: track, cornerWidth: width / 2, cornerHeight: width / 2, transform: nil)
    ctx.addPath(trackPath)
    ctx.setFillColor(color(0xFFFFFF, 0.10))
    ctx.fillPath()

    let filled = CGRect(x: x, y: bottom, width: width, height: track.height * fill)
    let fillPath = CGPath(roundedRect: filled, cornerWidth: width / 2, cornerHeight: width / 2, transform: nil)

    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 60, color: glow)
    ctx.addPath(fillPath)
    ctx.setFillColor(colors[0])
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(fillPath)
    ctx.clip()
    ctx.drawLinearGradient(gradient(colors), start: CGPoint(x: 0, y: filled.minY), end: CGPoint(x: 0, y: filled.maxY), options: [])
    ctx.restoreGState()

    guard knob else { return }
    let r = width * 0.95
    let center = CGPoint(x: x + width / 2, y: filled.maxY)
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 36, color: glow)
    ctx.setFillColor(color(0xFFFFFF))
    ctx.fillEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
    ctx.restoreGState()
}

func renderIcon(size: Int) -> CGImage {
    let s = CGFloat(size) / 1024
    let ctx = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.scaleBy(x: s, y: s)

    // Squircle body on Apple's 1024 grid: 824 pt body, 100 pt margin.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let bodyPath = CGPath(roundedRect: body, cornerWidth: 186, cornerHeight: 186, transform: nil)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: color(0x000000, 0.45))
    ctx.addPath(bodyPath)
    ctx.setFillColor(color(0x0B0D18))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(bodyPath)
    ctx.clip()
    ctx.drawLinearGradient(gradient([color(0x232A52), color(0x0A0C17)]), start: CGPoint(x: 0, y: body.maxY), end: CGPoint(x: 0, y: body.minY), options: [])
    // Colour spill from the lit edges.
    ctx.drawRadialGradient(gradient([color(0x4FD8FF, 0.30), color(0x4FD8FF, 0)]), startCenter: CGPoint(x: 800, y: 560), startRadius: 0, endCenter: CGPoint(x: 800, y: 560), endRadius: 420, options: [])
    ctx.drawRadialGradient(gradient([color(0xFF9A3D, 0.20), color(0xFF9A3D, 0)]), startCenter: CGPoint(x: 220, y: 420), startRadius: 0, endCenter: CGPoint(x: 220, y: 420), endRadius: 360, options: [])
    // Glass sheen across the top half.
    ctx.drawLinearGradient(gradient([color(0xFFFFFF, 0.10), color(0xFFFFFF, 0)]), start: CGPoint(x: 0, y: body.maxY), end: CGPoint(x: 0, y: body.midY + 40), options: [])
    ctx.restoreGState()

    // Hairline rim around the body.
    ctx.addPath(CGPath(roundedRect: body.insetBy(dx: 2, dy: 2), cornerWidth: 184, cornerHeight: 184, transform: nil))
    ctx.setStrokeColor(color(0xFFFFFF, 0.14))
    ctx.setLineWidth(4)
    ctx.strokePath()

    // Trackpad slab.
    let pad = CGRect(x: 196, y: 296, width: 632, height: 432)
    let padPath = CGPath(roundedRect: pad, cornerWidth: 64, cornerHeight: 64, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 30, color: color(0x000000, 0.55))
    ctx.addPath(padPath)
    ctx.setFillColor(color(0x161A30))
    ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(padPath)
    ctx.clip()
    ctx.drawLinearGradient(gradient([color(0xFFFFFF, 0.13), color(0xFFFFFF, 0.03)]), start: CGPoint(x: 0, y: pad.maxY), end: CGPoint(x: 0, y: pad.minY), options: [])
    ctx.restoreGState()
    ctx.addPath(padPath)
    ctx.setStrokeColor(color(0xFFFFFF, 0.22))
    ctx.setLineWidth(5)
    ctx.strokePath()

    // Rim light: the pad's border glows near the lit edges and fades toward the middle.
    let rim = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
        colors: [color(0xFF9A3D, 0.95), color(0xFF9A3D, 0), color(0x3EE6FF, 0), color(0x3EE6FF, 0.95)] as CFArray,
        locations: [0, 0.38, 0.62, 1]
    )!
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 22, color: color(0x3EE6FF, 0.6))
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    ctx.addPath(padPath)
    ctx.setLineWidth(6)
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    ctx.drawLinearGradient(rim, start: CGPoint(x: pad.minX, y: 0), end: CGPoint(x: pad.maxX, y: 0), options: [])
    ctx.endTransparencyLayer()
    ctx.restoreGState()

    // Brightness (left, warm) and volume (right, cool) rails.
    edgeBar(ctx, x: 236, bottom: 340, top: 684, width: 38, fill: 0.42,
            colors: [color(0xFF7A3D), color(0xFFD45C)], glow: color(0xFF9A3D, 0.9), knob: false)
    edgeBar(ctx, x: 750, bottom: 340, top: 684, width: 38, fill: 0.70,
            colors: [color(0x7B5CFF), color(0x3EE6FF)], glow: color(0x3EE6FF, 0.95), knob: true)

    return ctx.makeImage()!
}

func writePNG(_ image: CGImage, to url: URL) {
    let rep = NSBitmapImageRep(cgImage: image)
    try! rep.representation(using: .png, properties: [:])!.write(to: url)
}

let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try! FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

for base in [16, 32, 128, 256, 512] {
    writePNG(renderIcon(size: base), to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    writePNG(renderIcon(size: base * 2), to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}

let resources = root.appendingPathComponent("Resources")
try! FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
writePNG(renderIcon(size: 1024), to: resources.appendingPathComponent("AppIcon-1024.png"))

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", resources.appendingPathComponent("AppIcon.icns").path]
try! iconutil.run()
iconutil.waitUntilExit()
print(iconutil.terminationStatus == 0 ? "Wrote Resources/AppIcon.icns" : "iconutil failed")
