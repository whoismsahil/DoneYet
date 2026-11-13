// Renders the app icons (primary + alternates) and their in-app preview images.
//
// Every icon shares one wordless mark — a question mark whose hook flows into a check
// ("Done yet?" → done) over the widget's soft circle — and only the colour pair changes.
//
// Usage (from the repository root):
//   swift Tools/render-app-icons.swift

import AppKit

struct IconPalette {
    let name: String          // AppIconOption raw value
    let iconSet: String       // .appiconset folder name
    let background: NSColor
    let foreground: NSColor
}

func color(_ hex: UInt32) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: 1
    )
}

let palettes = [
    IconPalette(name: "ink", iconSet: "AppIcon", background: color(0x141414), foreground: color(0xD7E29E)),
    IconPalette(name: "sage", iconSet: "Sage", background: color(0xD7E29E), foreground: color(0x5F7F45)),
    IconPalette(name: "tide", iconSet: "Tide", background: color(0x2F5675), foreground: color(0xEEF6F8)),
    IconPalette(name: "blush", iconSet: "Blush", background: color(0xF0D1DC), foreground: color(0x6E3A4E)),
    IconPalette(name: "sand", iconSet: "Sand", background: color(0xEBDEC5), foreground: color(0x5E4F38)),
    IconPalette(name: "grape", iconSet: "Grape", background: color(0x4E3672), foreground: color(0xF1EBFD))
]

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let assets = root.appendingPathComponent("Done Yet?/Assets.xcassets")
/// The question-mark-into-check stroke, in 1024-point icon space with y pointing down.
func questionCheckPath() -> CGPath {
    let path = CGMutablePath()
    let center = CGPoint(x: 520, y: 432)
    let radius: CGFloat = 176
    path.move(to: CGPoint(x: center.x - radius, y: center.y))
    path.addArc(center: center, radius: radius, startAngle: .pi, endAngle: .pi * 0.24, clockwise: false)
    path.addLine(to: CGPoint(x: 472, y: 756))   // the hook's stem, which is the check's long arm
    path.addLine(to: CGPoint(x: 356, y: 640))   // the check's short arm
    return path
}

func render(_ palette: IconPalette, size: Int) -> Data {
    let side = CGFloat(size)
    let scale = side / 1024
    // Opaque sRGB bitmap: App Store icons must not have an alpha channel.
    guard let context = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    ) else { fatalError("Could not create bitmap context") }

    context.scaleBy(x: scale, y: scale)
    context.setFillColor(palette.background.cgColor)
    context.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))

    // The widget's soft circle, pushed toward the bottom-right corner.
    context.setFillColor(palette.foreground.withAlphaComponent(0.14).cgColor)
    context.fillEllipse(in: CGRect(x: 300, y: -140, width: 900, height: 900))

    // Flip to y-down so the mark's coordinates read naturally.
    context.translateBy(x: 0, y: 1024)
    context.scaleBy(x: 1, y: -1)
    context.addPath(questionCheckPath())
    context.setStrokeColor(palette.foreground.cgColor)
    context.setLineWidth(124)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.strokePath()

    guard let image = context.makeImage(),
          let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
        fatalError("Could not encode PNG")
    }
    return png
}

func write(_ data: Data, to url: URL) {
    do { try data.write(to: url) } catch { fatalError("Could not write \(url.path): \(error)") }
}

for palette in palettes {
    let iconFile = palette.iconSet == "AppIcon" ? "AppIcon.png" : "\(palette.iconSet).png"
    write(render(palette, size: 1024), to: assets.appendingPathComponent("\(palette.iconSet).appiconset/\(iconFile)"))
    write(
        render(palette, size: 512),
        to: assets.appendingPathComponent("AppIconPreview-\(palette.name).imageset/AppIconPreview-\(palette.name).png")
    )
    print("Rendered \(palette.name)")
}
