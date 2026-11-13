// Renders the app icons (primary + alternates) and their in-app preview images.
//
// Every icon shares one layout — the widget's stacked "DONE / YET?" label in Fira Mono Bold,
// sitting in the widget's soft circle — and only the colour pair changes per option.
//
// Usage (from the repository root):
//   swift Tools/render-app-icons.swift

import AppKit
import CoreText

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
let fontURL = root.appendingPathComponent("Done Yet?/Fonts/FiraMono-Bold.ttf")

guard CTFontManagerRegisterFontsForURL(fontURL as CFURL, .process, nil),
      let font = NSFont(name: "FiraMono-Bold", size: 270) else {
    fatalError("Could not load \(fontURL.path)")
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

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    context.scaleBy(x: scale, y: scale)

    palette.background.setFill()
    NSRect(x: 0, y: 0, width: 1024, height: 1024).fill()

    // The widget's soft circle, pushed toward the bottom-right corner.
    palette.foreground.withAlphaComponent(0.13).setFill()
    NSBezierPath(ovalIn: NSRect(x: 250, y: -170, width: 940, height: 940)).fill()

    // Stacked, right-aligned label, as on the widget's button.
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .right
    paragraph.minimumLineHeight = 262
    paragraph.maximumLineHeight = 262
    let label = NSAttributedString(string: "DONE\nYET?", attributes: [
        .font: font,
        .foregroundColor: palette.foreground,
        .paragraphStyle: paragraph,
        .kern: -6
    ])
    label.draw(in: NSRect(x: 0, y: 150, width: 870, height: 560))

    NSGraphicsContext.restoreGraphicsState()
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
