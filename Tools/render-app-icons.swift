// Renders the app icons (primary + alternates) and their in-app preview images.
//
// Each icon is a small character on a single flat background tinted to match: one chunky,
// softly rounded shape that winks with a check-mark eye ("done!"). Every colour option has its
// own shape — a speech bubble asking "Done yet?", the widget's dome, a pet-eared squircle, and more.
//
// Usage (from the repository root):
//   swift Tools/render-app-icons.swift

import AppKit

enum Character {
    case bubble, dome, bean, triangle, eared, capsule

    /// Where the face sits relative to the icon centre, and how much it tilts with the body.
    var face: (offset: CGPoint, rotation: CGFloat) {
        switch self {
        case .bubble: (CGPoint(x: 20, y: -30), 0)
        case .dome: (CGPoint(x: 0, y: 40), 0)
        case .bean: (CGPoint(x: 10, y: -10), -0.3)
        case .triangle: (CGPoint(x: 0, y: 120), 0)
        case .eared: (CGPoint(x: 0, y: 70), 0.12)
        case .capsule: (CGPoint(x: 10, y: -20), 0.38)
        }
    }
}

struct IconStyle {
    let name: String          // AppIconOption raw value
    let iconSet: String       // .appiconset folder name
    let background: CGColor
    let body: CGColor
    let character: Character
}

func color(_ hex: UInt32) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: 1
    )
}

let styles = [
    IconStyle(name: "ink", iconSet: "AppIcon", background: color(0xF3F3F1), body: color(0x111111), character: .bubble),
    IconStyle(name: "sage", iconSet: "Sage", background: color(0xE9F2DE), body: color(0x4E9A4A), character: .dome),
    IconStyle(name: "tide", iconSet: "Tide", background: color(0xE4EDF8), body: color(0x2D74D6), character: .bean),
    IconStyle(name: "blush", iconSet: "Blush", background: color(0xFCE6EB), body: color(0xE9425F), character: .triangle),
    IconStyle(name: "sand", iconSet: "Sand", background: color(0xFBEEDD), body: color(0xF08A1C), character: .eared),
    IconStyle(name: "grape", iconSet: "Grape", background: color(0xEFE8F8), body: color(0x7348C2), character: .capsule)
]

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let assets = root.appendingPathComponent("Done Yet?/Assets.xcassets")
let center = CGPoint(x: 512, y: 512)

/// Fills `path` and strokes it with a wide round join, which rounds every corner softly.
func fillRounded(_ path: CGPath, color: CGColor, cornerWidth: CGFloat, in context: CGContext) {
    context.addPath(path)
    context.setFillColor(color)
    context.setStrokeColor(color)
    context.setLineWidth(cornerWidth)
    context.setLineJoin(.round)
    context.drawPath(using: .fillStroke)
}

func polygon(_ points: [CGPoint]) -> CGPath {
    let path = CGMutablePath()
    path.addLines(between: points)
    path.closeSubpath()
    return path
}

/// Draws the character's body. Drawing happens in 1024-point space with y pointing down.
func drawBody(_ character: Character, color: CGColor, in context: CGContext) {
    context.setFillColor(color)
    switch character {
    case .bubble:
        context.fillEllipse(in: CGRect(x: 222, y: 190, width: 600, height: 600))
        fillRounded(polygon([CGPoint(x: 330, y: 590), CGPoint(x: 236, y: 826), CGPoint(x: 510, y: 730)]), color: color, cornerWidth: 70, in: context)
    case .dome:
        // A round top on a flat base, like the widget's soft circle rising from the bottom.
        context.fillEllipse(in: CGRect(x: 222, y: 210, width: 580, height: 580))
        context.fill(CGRect(x: 222, y: 500, width: 580, height: 200))
        context.addPath(CGPath(roundedRect: CGRect(x: 222, y: 560, width: 580, height: 240), cornerWidth: 80, cornerHeight: 80, transform: nil))
        context.fillPath()
    case .bean:
        context.saveGState()
        context.translateBy(x: center.x, y: center.y)
        context.rotate(by: -0.3)
        context.fillEllipse(in: CGRect(x: -330, y: -230, width: 660, height: 460))
        context.restoreGState()
    case .triangle:
        fillRounded(polygon([CGPoint(x: 512, y: 270), CGPoint(x: 790, y: 760), CGPoint(x: 234, y: 760)]), color: color, cornerWidth: 150, in: context)
    case .eared:
        context.saveGState()
        context.translateBy(x: center.x, y: center.y + 40)
        context.rotate(by: 0.12)
        fillRounded(polygon([CGPoint(x: -255, y: -40), CGPoint(x: -215, y: -305), CGPoint(x: -60, y: -190)]), color: color, cornerWidth: 70, in: context)
        fillRounded(polygon([CGPoint(x: 255, y: -40), CGPoint(x: 215, y: -305), CGPoint(x: 60, y: -190)]), color: color, cornerWidth: 70, in: context)
        context.addPath(CGPath(roundedRect: CGRect(x: -290, y: -200, width: 580, height: 480), cornerWidth: 160, cornerHeight: 160, transform: nil))
        context.fillPath()
        context.restoreGState()
    case .capsule:
        context.saveGState()
        context.translateBy(x: center.x, y: center.y)
        context.rotate(by: 0.38)
        context.addPath(CGPath(roundedRect: CGRect(x: -215, y: -320, width: 430, height: 640), cornerWidth: 215, cornerHeight: 215, transform: nil))
        context.fillPath()
        context.restoreGState()
    }
}

/// One pill eye and one check-mark eye: the character winks "done!".
func drawFace(_ character: Character, in context: CGContext) {
    let face = character.face
    let white = CGColor(gray: 1, alpha: 1)
    context.saveGState()
    context.translateBy(x: center.x + face.offset.x, y: center.y + face.offset.y)
    context.rotate(by: face.rotation)

    context.setFillColor(white)
    context.addPath(CGPath(roundedRect: CGRect(x: -124, y: -80, width: 66, height: 150), cornerWidth: 33, cornerHeight: 33, transform: nil))
    context.fillPath()

    context.setStrokeColor(white)
    context.setLineWidth(46)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.move(to: CGPoint(x: 30, y: 2))
    context.addLine(to: CGPoint(x: 70, y: 44))
    context.addLine(to: CGPoint(x: 142, y: -52))
    context.strokePath()
    context.restoreGState()
}

func render(_ style: IconStyle, size: Int) -> Data {
    // Opaque sRGB bitmap: App Store icons must not have an alpha channel.
    guard let context = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    ) else { fatalError("Could not create bitmap context") }

    let scale = CGFloat(size) / 1024
    context.scaleBy(x: scale, y: scale)
    context.setFillColor(style.background)
    context.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))

    // y-down, so shapes read like screen coordinates.
    context.translateBy(x: 0, y: 1024)
    context.scaleBy(x: 1, y: -1)
    drawBody(style.character, color: style.body, in: context)
    drawFace(style.character, in: context)

    guard let image = context.makeImage(),
          let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
        fatalError("Could not encode PNG")
    }
    return png
}

func write(_ data: Data, to url: URL) {
    do { try data.write(to: url) } catch { fatalError("Could not write \(url.path): \(error)") }
}

for style in styles {
    let iconFile = style.iconSet == "AppIcon" ? "AppIcon.png" : "\(style.iconSet).png"
    write(render(style, size: 1024), to: assets.appendingPathComponent("\(style.iconSet).appiconset/\(iconFile)"))
    write(
        render(style, size: 512),
        to: assets.appendingPathComponent("AppIconPreview-\(style.name).imageset/AppIconPreview-\(style.name).png")
    )
    print("Rendered \(style.name)")
}
