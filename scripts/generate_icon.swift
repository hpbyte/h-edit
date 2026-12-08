import AppKit
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: swift generate_icon.swift <output.icns> [preview.png]\n", stderr)
    exit(1)
}

let outputURL = URL(fileURLWithPath: CommandLine.arguments[1])
let previewURL = CommandLine.arguments.count >= 3 ? URL(fileURLWithPath: CommandLine.arguments[2]) : nil

try FileManager.default.createDirectory(
    at: outputURL.deletingLastPathComponent(),
    withIntermediateDirectories: true
)

let iconEntries: [(String, Int)] = [
    ("icp4", 16),
    ("icp5", 32),
    ("icp6", 64),
    ("ic07", 128),
    ("ic08", 256),
    ("ic09", 512),
    ("ic10", 1024),
    ("ic11", 32),
    ("ic12", 64),
    ("ic13", 256),
    ("ic14", 512)
]

func macOSSquirclePath(in rect: CGRect) -> CGPath {
    let minX = rect.minX
    let maxX = rect.maxX
    let minY = rect.minY
    let maxY = rect.maxY
    let r = min(rect.width, rect.height) * 0.2237
    let c = r * 0.718

    let path = CGMutablePath()
    path.move(to: CGPoint(x: minX + r, y: maxY))
    path.addLine(to: CGPoint(x: maxX - r, y: maxY))
    path.addCurve(
        to: CGPoint(x: maxX, y: maxY - r),
        control1: CGPoint(x: maxX - r + c, y: maxY),
        control2: CGPoint(x: maxX, y: maxY - r + c)
    )
    path.addLine(to: CGPoint(x: maxX, y: minY + r))
    path.addCurve(
        to: CGPoint(x: maxX - r, y: minY),
        control1: CGPoint(x: maxX, y: minY + r - c),
        control2: CGPoint(x: maxX - r + c, y: minY)
    )
    path.addLine(to: CGPoint(x: minX + r, y: minY))
    path.addCurve(
        to: CGPoint(x: minX, y: minY + r),
        control1: CGPoint(x: minX + r - c, y: minY),
        control2: CGPoint(x: minX, y: minY + r - c)
    )
    path.addLine(to: CGPoint(x: minX, y: maxY - r))
    path.addCurve(
        to: CGPoint(x: minX + r, y: maxY),
        control1: CGPoint(x: minX, y: maxY - r + c),
        control2: CGPoint(x: minX + r - c, y: maxY)
    )
    path.closeSubpath()
    return path
}

func makeGradient(_ colors: [NSColor], locations: [CGFloat]) -> CGGradient? {
    let cgColors = colors.map { $0.cgColor } as CFArray
    return CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cgColors, locations: locations)
}

func drawRadialBloom(in ctx: CGContext, center: CGPoint, radius: CGFloat, color: NSColor, alpha: CGFloat) {
    guard let grad = makeGradient(
        [
            color.withAlphaComponent(alpha),
            color.withAlphaComponent(alpha * 0.45),
            color.withAlphaComponent(0.0)
        ],
        locations: [0.0, 0.52, 1.0]
    ) else { return }

    ctx.drawRadialGradient(
        grad,
        startCenter: center,
        startRadius: 0,
        endCenter: center,
        endRadius: radius,
        options: [.drawsAfterEndLocation]
    )
}

func fullQuillSilhouette(scale u: CGFloat) -> CGPath {
    let p = CGMutablePath()

    p.move(to: CGPoint(x: 232 * u, y: 214 * u))

    p.addCurve(
        to: CGPoint(x: 318 * u, y: 318 * u),
        control1: CGPoint(x: 256 * u, y: 248 * u),
        control2: CGPoint(x: 286 * u, y: 282 * u)
    )

    p.addCurve(
        to: CGPoint(x: 368 * u, y: 586 * u),
        control1: CGPoint(x: 268 * u, y: 416 * u),
        control2: CGPoint(x: 294 * u, y: 516 * u)
    )

    p.addCurve(
        to: CGPoint(x: 564 * u, y: 766 * u),
        control1: CGPoint(x: 422 * u, y: 660 * u),
        control2: CGPoint(x: 486 * u, y: 726 * u)
    )

    p.addCurve(
        to: CGPoint(x: 786 * u, y: 810 * u),
        control1: CGPoint(x: 650 * u, y: 810 * u),
        control2: CGPoint(x: 742 * u, y: 826 * u)
    )

    p.addCurve(
        to: CGPoint(x: 766 * u, y: 650 * u),
        control1: CGPoint(x: 806 * u, y: 774 * u),
        control2: CGPoint(x: 794 * u, y: 706 * u)
    )

    p.addCurve(
        to: CGPoint(x: 724 * u, y: 576 * u),
        control1: CGPoint(x: 752 * u, y: 622 * u),
        control2: CGPoint(x: 740 * u, y: 598 * u)
    )

    p.addCurve(
        to: CGPoint(x: 632 * u, y: 564 * u),
        control1: CGPoint(x: 694 * u, y: 564 * u),
        control2: CGPoint(x: 658 * u, y: 562 * u)
    )
    p.addCurve(
        to: CGPoint(x: 700 * u, y: 528 * u),
        control1: CGPoint(x: 658 * u, y: 550 * u),
        control2: CGPoint(x: 684 * u, y: 540 * u)
    )

    p.addCurve(
        to: CGPoint(x: 624 * u, y: 432 * u),
        control1: CGPoint(x: 678 * u, y: 492 * u),
        control2: CGPoint(x: 654 * u, y: 460 * u)
    )

    p.addCurve(
        to: CGPoint(x: 540 * u, y: 428 * u),
        control1: CGPoint(x: 596 * u, y: 424 * u),
        control2: CGPoint(x: 564 * u, y: 424 * u)
    )
    p.addCurve(
        to: CGPoint(x: 596 * u, y: 394 * u),
        control1: CGPoint(x: 564 * u, y: 414 * u),
        control2: CGPoint(x: 582 * u, y: 404 * u)
    )

    p.addCurve(
        to: CGPoint(x: 344 * u, y: 300 * u),
        control1: CGPoint(x: 530 * u, y: 332 * u),
        control2: CGPoint(x: 446 * u, y: 294 * u)
    )

    p.addCurve(
        to: CGPoint(x: 244 * u, y: 204 * u),
        control1: CGPoint(x: 306 * u, y: 266 * u),
        control2: CGPoint(x: 274 * u, y: 234 * u)
    )

    p.addCurve(
        to: CGPoint(x: 232 * u, y: 214 * u),
        control1: CGPoint(x: 236 * u, y: 198 * u),
        control2: CGPoint(x: 226 * u, y: 206 * u)
    )

    p.closeSubpath()
    return p
}

func upperFacetClipPath(scale u: CGFloat) -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 220 * u, y: 210 * u))
    p.addCurve(
        to: CGPoint(x: 786 * u, y: 810 * u),
        control1: CGPoint(x: 390 * u, y: 410 * u),
        control2: CGPoint(x: 575 * u, y: 630 * u)
    )
    p.addLine(to: CGPoint(x: 200 * u, y: 860 * u))
    p.addLine(to: CGPoint(x: 200 * u, y: 200 * u))
    p.closeSubpath()
    return p
}

func centralSpinePath(scale u: CGFloat) -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 236 * u, y: 210 * u))
    p.addCurve(
        to: CGPoint(x: 716 * u, y: 744 * u),
        control1: CGPoint(x: 386 * u, y: 388 * u),
        control2: CGPoint(x: 548 * u, y: 586 * u)
    )
    return p
}

func renderIcon(size: Int) -> Data? {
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
    ) else {
        return nil
    }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    guard let ctx = NSGraphicsContext.current?.cgContext else {
        NSGraphicsContext.restoreGraphicsState()
        return nil
    }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    let s = CGFloat(size)
    let u = s / 1024.0
    let inset = 100.0 * u
    let cardRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let squircle = macOSSquirclePath(in: cardRect)

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -14 * u),
        blur: 32 * u,
        color: NSColor(srgbRed: 0.25, green: 0.08, blue: 0.14, alpha: 0.30).cgColor
    )
    ctx.addPath(squircle)
    ctx.setFillColor(NSColor(srgbRed: 0.72, green: 0.30, blue: 0.36, alpha: 1).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    if let baseGrad = makeGradient(
        [
            NSColor(srgbRed: 0.905, green: 0.435, blue: 0.255, alpha: 1),
            NSColor(srgbRed: 0.755, green: 0.305, blue: 0.455, alpha: 1),
            NSColor(srgbRed: 0.445, green: 0.270, blue: 0.585, alpha: 1)
        ],
        locations: [0.0, 0.52, 1.0]
    ) {
        ctx.drawLinearGradient(
            baseGrad,
            start: CGPoint(x: cardRect.maxX, y: cardRect.maxY),
            end: CGPoint(x: cardRect.minX, y: cardRect.minY),
            options: []
        )
    }

    drawRadialBloom(
        in: ctx,
        center: CGPoint(x: cardRect.maxX - 60 * u, y: cardRect.maxY - 50 * u),
        radius: 580 * u,
        color: NSColor(srgbRed: 1.000, green: 0.745, blue: 0.320, alpha: 1),
        alpha: 0.96
    )

    drawRadialBloom(
        in: ctx,
        center: CGPoint(x: cardRect.minX + 110 * u, y: cardRect.maxY - 110 * u),
        radius: 520 * u,
        color: NSColor(srgbRed: 0.940, green: 0.360, blue: 0.480, alpha: 1),
        alpha: 0.76
    )

    drawRadialBloom(
        in: ctx,
        center: CGPoint(x: cardRect.minX + 95 * u, y: cardRect.minY + 100 * u),
        radius: 540 * u,
        color: NSColor(srgbRed: 0.340, green: 0.555, blue: 0.955, alpha: 1),
        alpha: 0.78
    )

    drawRadialBloom(
        in: ctx,
        center: CGPoint(x: cardRect.maxX - 85 * u, y: cardRect.minY + 110 * u),
        radius: 490 * u,
        color: NSColor(srgbRed: 0.805, green: 0.285, blue: 0.575, alpha: 1),
        alpha: 0.68
    )

    let quill = fullQuillSilhouette(scale: u)
    let upperClip = upperFacetClipPath(scale: u)
    let spine = centralSpinePath(scale: u)

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 10 * u, height: -24 * u),
        blur: 44 * u,
        color: NSColor(srgbRed: 0.30, green: 0.07, blue: 0.17, alpha: 0.42).cgColor
    )
    ctx.addPath(quill)
    ctx.setFillColor(NSColor(srgbRed: 1.0, green: 0.95, blue: 0.92, alpha: 0.88).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(quill)
    ctx.clip()

    if let bodyGrad = makeGradient(
        [
            NSColor(srgbRed: 1.000, green: 0.988, blue: 0.968, alpha: 0.95),
            NSColor(srgbRed: 0.992, green: 0.905, blue: 0.885, alpha: 0.82),
            NSColor(srgbRed: 0.915, green: 0.775, blue: 0.875, alpha: 0.70)
        ],
        locations: [0.0, 0.52, 1.0]
    ) {
        ctx.drawLinearGradient(
            bodyGrad,
            start: CGPoint(x: 780 * u, y: 810 * u),
            end: CGPoint(x: 240 * u, y: 210 * u),
            options: []
        )
    }

    ctx.saveGState()
    ctx.addPath(upperClip)
    ctx.clip()
    if let upperPlaneGrad = makeGradient(
        [
            NSColor(srgbRed: 1.000, green: 0.996, blue: 0.985, alpha: 0.98),
            NSColor(srgbRed: 1.000, green: 0.965, blue: 0.945, alpha: 0.86),
            NSColor(srgbRed: 0.960, green: 0.875, blue: 0.935, alpha: 0.72)
        ],
        locations: [0.0, 0.55, 1.0]
    ) {
        ctx.drawLinearGradient(
            upperPlaneGrad,
            start: CGPoint(x: 760 * u, y: 800 * u),
            end: CGPoint(x: 280 * u, y: 310 * u),
            options: []
        )
    }
    ctx.restoreGState()

    drawRadialBloom(
        in: ctx,
        center: CGPoint(x: 685 * u, y: 745 * u),
        radius: 260 * u,
        color: NSColor(srgbRed: 1.0, green: 0.99, blue: 0.95, alpha: 1),
        alpha: 0.92
    )

    drawRadialBloom(
        in: ctx,
        center: CGPoint(x: 420 * u, y: 370 * u),
        radius: 230 * u,
        color: NSColor(srgbRed: 0.78, green: 0.52, blue: 0.74, alpha: 1),
        alpha: 0.34
    )

    ctx.saveGState()
    ctx.addPath(spine)
    ctx.setStrokeColor(NSColor(srgbRed: 0.68, green: 0.36, blue: 0.48, alpha: 0.22).cgColor)
    ctx.setLineWidth(max(1.5, 18.0 * u))
    ctx.setLineCap(.round)
    ctx.strokePath()

    ctx.addPath(spine)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.90).cgColor)
    ctx.setLineWidth(max(1.0, 7.5 * u))
    ctx.setLineCap(.round)
    ctx.strokePath()
    ctx.restoreGState()

    ctx.addPath(quill)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.78).cgColor)
    ctx.setLineWidth(max(1.5, 11.0 * u))
    ctx.strokePath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(quill)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.55).cgColor)
    ctx.setLineWidth(max(1.0, 2.8 * u))
    ctx.strokePath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.36).cgColor)
    ctx.setLineWidth(max(1.0, 6.0 * u))
    ctx.strokePath()
    ctx.restoreGState()

    ctx.restoreGState()

    ctx.addPath(squircle)
    ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.10).cgColor)
    ctx.setLineWidth(max(0.75, 2.0 * u))
    ctx.strokePath()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

var cache: [Int: Data] = [:]
var body = Data()

for (osType, px) in iconEntries {
    let png: Data
    if let cached = cache[px] {
        png = cached
    } else {
        guard let rendered = renderIcon(size: px) else {
            fputs("Failed to render \(px)px icon\n", stderr)
            exit(1)
        }
        cache[px] = rendered
        png = rendered
    }

    body.append(contentsOf: osType.utf8)
    var chunkLength = UInt32(png.count + 8).bigEndian
    withUnsafeBytes(of: &chunkLength) { body.append(contentsOf: $0) }
    body.append(png)
}

var icns = Data()
icns.append(contentsOf: "icns".utf8)
var totalLength = UInt32(body.count + 8).bigEndian
withUnsafeBytes(of: &totalLength) { icns.append(contentsOf: $0) }
icns.append(body)

try icns.write(to: outputURL)

if let previewURL, let previewData = cache[512] ?? renderIcon(size: 512) {
    try previewData.write(to: previewURL)
}
