// Draws the app icon and the launch-screen mark from the Fazo logo (assets/logo.svg: F, trail and star on a
// 256-unit grid), white on #0071e3.
//
//   swift scripts/icons.swift            (macOS, Command Line Tools are enough)
//
// Writes into Fazo/Resources/Assets.xcassets:
//   AppIcon.appiconset/AppIcon.png         1024×1024, full bleed, no alpha, no rounded corners (iOS masks it)
//   AppIcon.appiconset/AppIcon-Dark.png    iOS 18+ dark appearance: white F, blue star on transparent (system draws the dark plate)
//   AppIcon.appiconset/AppIcon-Tinted.png  iOS 18+ tinted appearance: grayscale, the star and its trail a step darker
//   LaunchIcon.imageset/LaunchIcon@{1,2,3}x.png  the mark as people see it on the Home Screen (continuous corners), 80 pt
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
/// Tinted icon: the star and its trail, so they stay apart from the F.
let silver = CGColor(colorSpace: srgb, components: [0.7, 0.7, 0.7, 1])!

/// The outlines of assets/logo.svg by id. Only absolute M, C, Q, L and Z are used there.
func outlines() throws -> [String: CGPath] {
    let svg = try String(contentsOf: root.appendingPathComponent("assets/logo.svg"), encoding: .utf8)
    func all(_ pattern: String, _ text: String) -> [[String]] {
        let regex = try! NSRegularExpression(pattern: pattern)
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { m in
            (0..<m.numberOfRanges).map { Range(m.range(at: $0), in: text).map { String(text[$0]) } ?? "" }
        }
    }
    var result: [String: CGPath] = [:]
    for path in all("<path id=\"(\\w+)\"[^>]*? d=\"([^\"]+)\"", svg) {
        let shape = CGMutablePath()
        for step in all("([MCQLZ])([^MCQLZ]*)", path[2]) {
            let v = all("-?\\d*\\.?\\d+", step[2]).map { CGFloat(Double($0[0])!) }
            let p = stride(from: 0, to: v.count - 1, by: 2).map { CGPoint(x: v[$0], y: v[$0 + 1]) }
            switch step[1] {
            case "M": shape.move(to: p[0])
            case "L": p.forEach { shape.addLine(to: $0) }
            case "Q": stride(from: 0, to: p.count, by: 2).forEach { shape.addQuadCurve(to: p[$0 + 1], control: p[$0]) }
            case "C": stride(from: 0, to: p.count, by: 3).forEach { shape.addCurve(to: p[$0 + 2], control1: p[$0], control2: p[$0 + 1]) }
            default: shape.closeSubpath()
            }
        }
        result[path[1]] = shape
    }
    return result
}
let logo = try outlines()

/// The mark centred by its bounding box (centre 120.4, 124.75; 239 high); `share` — its height as a part of the tile.
func drawMark(_ ctx: CGContext, size: CGFloat, share: CGFloat = 0.64, letter: CGColor, star: CGColor) {
    let k = size * share / 239
    ctx.saveGState()
    // SVG y grows downwards.
    ctx.translateBy(x: size / 2, y: size / 2)
    ctx.scaleBy(x: k, y: -k)
    ctx.translateBy(x: -120.4, y: -124.75)
    for (id, color) in [("F", letter), ("Iz", star), ("Yulduz", star)] {
        ctx.setFillColor(color)
        ctx.addPath(logo[id]!)
        ctx.fillPath()
    }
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
    drawMark(ctx, size: CGFloat(px), letter: white, star: white)
    try write(ctx.makeImage()!, to: iconset.appendingPathComponent("AppIcon.png"))
}

// 2. Dark appearance (iOS 18+): transparent background, the logo in its night colours.
do {
    let px = 1024
    let ctx = canvas(px, alpha: true)
    drawMark(ctx, size: CGFloat(px), letter: white, star: blueDark)
    try write(ctx.makeImage()!, to: iconset.appendingPathComponent("AppIcon-Dark.png"))
}

// 3. Tinted appearance (iOS 18+): grayscale, the system applies the tint.
do {
    let px = 1024
    let ctx = canvas(px, alpha: true)
    drawMark(ctx, size: CGFloat(px), letter: white, star: silver)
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
    drawMark(ctx, size: CGFloat(px), letter: white, star: white)
    try write(ctx.makeImage()!, to: launchset.appendingPathComponent("LaunchIcon@\(scale)x.png"))
}
