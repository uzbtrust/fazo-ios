// Draws the app icon and the launch-screen mark from the website's icon geometry
// (assets/icon-source.svg: a #0071e3 square, white check `m19.2 33 8.3 8.3L44.8 22.6`, stroke 6, round).
//
//   swift scripts/icons.swift            (macOS, Command Line Tools are enough)
//
// Writes into Fazo/Resources/Assets.xcassets:
//   AppIcon.appiconset/AppIcon.png         1024×1024, full bleed, no alpha, no rounded corners (iOS masks it)
//   AppIcon.appiconset/AppIcon-Dark.png    iOS 18+ dark appearance: check on transparent (system draws the dark plate)
//   AppIcon.appiconset/AppIcon-Tinted.png  iOS 18+ tinted appearance: grayscale check on transparent
//   LaunchIcon.imageset/LaunchIcon@{1,2,3}x.png  the mark as people see it on the Home Screen (continuous corners), 80 pt
//
// Optical centring: the check's bounding box is centred in the SVG (32, 31.95 on a 64 grid) but its weight sits low
// (the stroke's centroid is at 32.1, 33.6). The glyph is raised by 0.8 units — half that difference — so it reads
// as centred rather than sagging.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let root = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : FileManager.default.currentDirectoryPath)
let catalog = root.appendingPathComponent("Fazo/Resources/Assets.xcassets")
let srgb = CGColorSpace(name: CGColorSpace.sRGB)!
let gray = CGColorSpace(name: CGColorSpace.genericGrayGamma2_2)!

let blue = CGColor(colorSpace: srgb, components: [0x00 / 255.0, 0x71 / 255.0, 0xE3 / 255.0, 1])!
let blueDark = CGColor(colorSpace: srgb, components: [0x0A / 255.0, 0x84 / 255.0, 0xFF / 255.0, 1])!
let white = CGColor(colorSpace: srgb, components: [1, 1, 1, 1])!

// The check on the 64-unit grid, raised for optical centring.
let lift: CGFloat = 0.8
let check: [CGPoint] = [CGPoint(x: 19.2, y: 33), CGPoint(x: 27.5, y: 41.3), CGPoint(x: 44.8, y: 22.6)]
    .map { CGPoint(x: $0.x, y: $0.y - lift) }
let strokeWidth: CGFloat = 6

func strokeCheck(_ ctx: CGContext, size: CGFloat, color: CGColor) {
    let k = size / 64
    ctx.saveGState()
    // SVG y grows downwards.
    ctx.translateBy(x: 0, y: size)
    ctx.scaleBy(x: 1, y: -1)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(strokeWidth * k)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: check[0].x * k, y: check[0].y * k))
    for p in check.dropFirst() { ctx.addLine(to: CGPoint(x: p.x * k, y: p.y * k)) }
    ctx.strokePath()
    ctx.restoreGState()
}

/// Superellipse |x|^n + |y|^n = 1 — the iOS icon outline is close to n ≈ 5.
func squircle(in rect: CGRect, n: CGFloat = 5) -> CGPath {
    let path = CGMutablePath()
    let steps = 720
    for i in 0...steps {
        let t = CGFloat(i) / CGFloat(steps) * 2 * .pi
        let c = cos(t), s = sin(t)
        let x = pow(abs(c), 2 / n) * (c < 0 ? -1 : 1)
        let y = pow(abs(s), 2 / n) * (s < 0 ? -1 : 1)
        let p = CGPoint(x: rect.midX + x * rect.width / 2, y: rect.midY + y * rect.height / 2)
        if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
    }
    path.closeSubpath()
    return path
}

func write(_ image: CGImage, to url: URL) throws {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        throw NSError(domain: "icons", code: 1)
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { throw NSError(domain: "icons", code: 2) }
    print("wrote \(url.path.replacingOccurrences(of: root.path + "/", with: "")) \(image.width)×\(image.height) alpha=\(image.alphaInfo.rawValue)")
}

func canvas(_ px: Int, alpha: Bool, space: CGColorSpace = srgb) -> CGContext {
    let info: UInt32 = space.model == .monochrome
        ? (alpha ? CGImageAlphaInfo.premultipliedLast.rawValue : CGImageAlphaInfo.none.rawValue)
        : (alpha ? CGImageAlphaInfo.premultipliedLast.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue)
    let ctx = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: info)!
    ctx.interpolationQuality = .high
    ctx.setShouldAntialias(true)
    return ctx
}

let iconset = catalog.appendingPathComponent("AppIcon.appiconset")

// 1. Primary icon: opaque, full bleed.
do {
    let px = 1024
    let ctx = canvas(px, alpha: false)
    ctx.setFillColor(blue)
    ctx.fill(CGRect(x: 0, y: 0, width: px, height: px))
    strokeCheck(ctx, size: CGFloat(px), color: white)
    try write(ctx.makeImage()!, to: iconset.appendingPathComponent("AppIcon.png"))
}

// 2. Dark appearance (iOS 18+): transparent background, brighter blue check.
do {
    let px = 1024
    let ctx = canvas(px, alpha: true)
    strokeCheck(ctx, size: CGFloat(px), color: blueDark)
    try write(ctx.makeImage()!, to: iconset.appendingPathComponent("AppIcon-Dark.png"))
}

// 3. Tinted appearance (iOS 18+): grayscale, the system applies the tint.
do {
    let px = 1024
    let ctx = canvas(px, alpha: true)
    strokeCheck(ctx, size: CGFloat(px), color: white)
    try write(ctx.makeImage()!, to: iconset.appendingPathComponent("AppIcon-Tinted.png"))
}

// 4. Launch-screen mark, 80 pt, shaped like the Home Screen icon.
let launchPoints: CGFloat = 80
let launchset = catalog.appendingPathComponent("LaunchIcon.imageset")
for scale in [1, 2, 3] {
    let px = Int(launchPoints) * scale
    let ctx = canvas(px, alpha: true)
    let rect = CGRect(x: 0, y: 0, width: px, height: px)
    ctx.addPath(squircle(in: rect))
    ctx.clip()
    ctx.setFillColor(blue)
    ctx.fill(rect)
    strokeCheck(ctx, size: CGFloat(px), color: white)
    try write(ctx.makeImage()!, to: launchset.appendingPathComponent("LaunchIcon@\(scale)x.png"))
}
