// Draws Resources/AppIcon.icns. Run from the repo: swift scripts/make-icon.swift
import AppKit

func color(_ red: Double, _ green: Double, _ blue: Double, _ alpha: Double = 1) -> CGColor {
    CGColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
}

func draw(_ pixels: Int) -> Data {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let context = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    // Everything below is on a canvas of 1024 points, with macOS's usual margin.
    context.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)
    let small = pixels <= 32

    let tile = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 186, cornerHeight: 186, transform: nil)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -10 * CGFloat(pixels) / 1024), blur: 24 * CGFloat(pixels) / 1024, color: color(0, 0, 0, 0.35))
    context.addPath(tile)
    context.setFillColor(color(0.04, 0.045, 0.055))
    context.fillPath()
    context.restoreGState()

    context.saveGState()
    context.addPath(tile)
    context.clip()
    let shade = CGGradient(colorsSpace: space, colors: [color(0.12, 0.14, 0.17), color(0.03, 0.035, 0.045)] as CFArray, locations: [0, 1])!
    context.drawLinearGradient(shade, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    context.restoreGState()

    // The outline is open at the top, like the panel's.
    if !small {
        let line = CGPath(roundedRect: CGRect(x: 212, y: 212, width: 600, height: 600), cornerWidth: 84, cornerHeight: 84, transform: nil)
        context.saveGState()
        context.addRect(CGRect(x: 0, y: 0, width: 1024, height: 1024))
        context.addRect(CGRect(x: 330, y: 780, width: 150, height: 64))
        context.clip(using: .evenOdd)
        context.addPath(line)
        context.setStrokeColor(color(1, 1, 1, 0.5))
        context.setLineWidth(12)
        context.strokePath()
        context.restoreGState()
    }

    let pulse = CGMutablePath()
    let points = small
        ? [(170, 500), (370, 500), (470, 760), (600, 250), (690, 500), (854, 500)]
        : [(270, 500), (400, 500), (478, 690), (582, 330), (646, 500), (754, 500)]
    pulse.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
    context.setShadow(offset: .zero, blur: 46 * CGFloat(pixels) / 1024, color: color(0.62, 0.82, 0.98, 0.55))
    context.addPath(pulse)
    context.setStrokeColor(color(0.62, 0.82, 0.98))
    context.setLineWidth(small ? 84 : 38)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.strokePath()
    return NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
}

let files = FileManager.default
let folder = files.temporaryDirectory.appending(path: "sysbox-\(UUID().uuidString).iconset")
try files.createDirectory(at: folder, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try draw(size).write(to: folder.appending(path: "icon_\(size)x\(size).png"))
    try draw(size * 2).write(to: folder.appending(path: "icon_\(size)x\(size)@2x.png"))
}
let iconutil = Process()
iconutil.executableURL = URL(filePath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", folder.path, "-o", "Resources/AppIcon.icns"]
try iconutil.run()
iconutil.waitUntilExit()
try files.removeItem(at: folder)
exit(iconutil.terminationStatus)
