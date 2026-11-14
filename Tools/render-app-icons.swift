// Renders the app icons (primary + alternates), their in-app preview images, the widget pets,
// and the asset catalog entries for all of them.
//
// Every icon is a cat: a chunky, softly rounded head with ears and two vertical pill eyes, on a
// single flat background tinted to match. Each colour option is a different cat — head shape,
// ears, tilt and eyes all vary. The pets share the look: one flat silhouette (tinted at runtime)
// with the same pill eyes cut out of it.
//
// Usage (from the repository root):
//   swift Tools/render-app-icons.swift

import AppKit

struct Cat {
    enum Ears {
        case pointy, rounded, tall, tiny, folded, splayed
    }

    var name: String            // AppIconOption raw value
    var iconSet: String         // .appiconset folder name ("AppIcon" is the primary icon)
    var background: UInt32
    var body: UInt32
    var head: CGSize            // head width and height
    var headCorner: CGFloat     // corner radius; half the smaller side makes it round
    var ears: Ears
    var tilt: CGFloat           // radians, clockwise
    var eyeGap: CGFloat = 160
    var eyeY: CGFloat = 60      // from the head's centre, down
    var eyeHeight: CGFloat = 150
}

let cats = [
    // Free
    Cat(name: "orange", iconSet: "AppIcon", background: 0xFBEEDD, body: 0xF08A1C,
        head: CGSize(width: 580, height: 480), headCorner: 160, ears: .pointy, tilt: 0.12),
    Cat(name: "green", iconSet: "Green", background: 0xE6F2DC, body: 0x4E9A4A,
        head: CGSize(width: 580, height: 560), headCorner: 280, ears: .rounded, tilt: -0.08,
        eyeGap: 140, eyeY: 80),
    // Pro
    Cat(name: "ink", iconSet: "Ink", background: 0xF2F2EF, body: 0x161616,
        head: CGSize(width: 500, height: 540), headCorner: 190, ears: .tall, tilt: 0,
        eyeGap: 140, eyeY: 50, eyeHeight: 160),
    Cat(name: "tide", iconSet: "Tide", background: 0xE2ECF8, body: 0x2D74D6,
        head: CGSize(width: 660, height: 440), headCorner: 200, ears: .splayed, tilt: -0.12,
        eyeGap: 200, eyeY: 50),
    Cat(name: "blush", iconSet: "Blush", background: 0xFCE6EC, body: 0xE65C7B,
        head: CGSize(width: 570, height: 520), headCorner: 240, ears: .folded, tilt: 0.06),
    Cat(name: "grape", iconSet: "Grape", background: 0xEEE7F8, body: 0x7348C2,
        head: CGSize(width: 620, height: 520), headCorner: 260, ears: .rounded, tilt: 0.16,
        eyeGap: 130, eyeY: 70, eyeHeight: 120),
    Cat(name: "berry", iconSet: "Berry", background: 0xFBE3E1, body: 0xD7392F,
        head: CGSize(width: 560, height: 470), headCorner: 150, ears: .tall, tilt: -0.07,
        eyeY: 70),
    Cat(name: "lemon", iconSet: "Lemon", background: 0xFAF3D5, body: 0xDDA000,
        head: CGSize(width: 680, height: 380), headCorner: 180, ears: .tiny, tilt: 0,
        eyeGap: 170, eyeY: 30, eyeHeight: 110),
    Cat(name: "mint", iconSet: "Mint", background: 0xDDF3EC, body: 0x1E9F83,
        head: CGSize(width: 560, height: 500), headCorner: 200, ears: .pointy, tilt: 0.22,
        eyeGap: 150, eyeY: 60),
    Cat(name: "cocoa", iconSet: "Cocoa", background: 0xF2EAE2, body: 0x87573A,
        head: CGSize(width: 600, height: 520), headCorner: 260, ears: .tall, tilt: 0.1,
        eyeGap: 150, eyeY: 80, eyeHeight: 170)
]

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let assets = root.appendingPathComponent("Done Yet?/Assets.xcassets")

func color(_ hex: UInt32) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: 1
    )
}

func polygon(_ points: [CGPoint]) -> CGPath {
    let path = CGMutablePath()
    path.addLines(between: points)
    path.closeSubpath()
    return path
}

/// The left ear (its base sits inside the head, so the join is seamless) and how round it is.
/// The right ear mirrors it, except for `.folded`. Rounder heads curve away sooner, so their
/// ears move inwards to stay seated.
func leftEar(_ ears: Cat.Ears, head: CGSize, headCorner: CGFloat) -> (points: [CGPoint], roundness: CGFloat) {
    let inset = max(0, headCorner - 180) * 0.5
    let top = -head.height / 2 + inset * 0.6
    let side = -head.width / 2 + inset
    switch ears {
    case .pointy, .folded:
        return ([CGPoint(x: side + 55, y: top + 60), CGPoint(x: side + 90, y: top - 105), CGPoint(x: side + 225, y: top + 25)], 60)
    case .rounded:
        return ([CGPoint(x: side + 60, y: top + 60), CGPoint(x: side + 105, y: top - 75), CGPoint(x: side + 230, y: top + 30)], 110)
    case .tall:
        return ([CGPoint(x: side + 60, y: top + 60), CGPoint(x: side + 80, y: top - 160), CGPoint(x: side + 210, y: top + 25)], 55)
    case .tiny:
        return ([CGPoint(x: side + 95, y: top + 45), CGPoint(x: side + 125, y: top - 50), CGPoint(x: side + 215, y: top + 35)], 55)
    case .splayed:
        return ([CGPoint(x: side + 70, y: top + 60), CGPoint(x: side + 20, y: top - 80), CGPoint(x: side + 215, y: top + 25)], 70)
    }
}

/// A right ear bent over at the tip.
func foldedRightEar(head: CGSize, headCorner: CGFloat) -> [CGPoint] {
    let inset = max(0, headCorner - 180) * 0.5
    let top = -head.height / 2 + inset * 0.6
    let side = head.width / 2 - inset
    return [CGPoint(x: side - 215, y: top + 25), CGPoint(x: side - 120, y: top - 80), CGPoint(x: side + 10, y: top - 30), CGPoint(x: side - 60, y: top + 60)]
}

/// Fills `points` and strokes them with a wide round join, which rounds every corner softly.
func fillRounded(_ points: [CGPoint], roundness: CGFloat, in context: CGContext) {
    context.addPath(polygon(points))
    context.setLineWidth(roundness)
    context.setLineJoin(.round)
    context.drawPath(using: .fillStroke)
}

func drawCat(_ cat: Cat, in context: CGContext, cutsEyes: Bool = false) {
    context.saveGState()
    // The head sits slightly low so the ears have room; y points down.
    context.translateBy(x: 512, y: 560)
    context.rotate(by: cat.tilt)

    let body = color(cat.body)
    context.setFillColor(body)
    context.setStrokeColor(body)

    let ear = leftEar(cat.ears, head: cat.head, headCorner: cat.headCorner)
    fillRounded(ear.points, roundness: ear.roundness, in: context)
    let mirrored = ear.points.map { CGPoint(x: -$0.x, y: $0.y) }
    fillRounded(cat.ears == .folded ? foldedRightEar(head: cat.head, headCorner: cat.headCorner) : mirrored, roundness: ear.roundness, in: context)

    let head = CGRect(x: -cat.head.width / 2, y: -cat.head.height / 2, width: cat.head.width, height: cat.head.height)
    context.addPath(CGPath(roundedRect: head, cornerWidth: cat.headCorner, cornerHeight: cat.headCorner, transform: nil))
    context.fillPath()

    drawEyes(gap: cat.eyeGap, y: cat.eyeY, height: cat.eyeHeight, cut: cutsEyes, in: context)
    context.restoreGState()
}

/// Two vertical pill eyes: white on an icon, cut out of a pet's silhouette.
func drawEyes(x: CGFloat = 0, gap: CGFloat, y: CGFloat, height: CGFloat, cut: Bool, in context: CGContext) {
    context.saveGState()
    if cut { context.setBlendMode(.clear) }
    context.setFillColor(CGColor(gray: 1, alpha: 1))
    let width = height * 0.44
    for eyeX in [x - gap / 2, x + gap / 2] {
        let eye = CGRect(x: eyeX - width / 2, y: y - height / 2, width: width, height: height)
        context.addPath(CGPath(roundedRect: eye, cornerWidth: width / 2, cornerHeight: width / 2, transform: nil))
    }
    context.fillPath()
    context.restoreGState()
}

func render(_ cat: Cat, size: Int) -> Data {
    // Opaque sRGB bitmap: App Store icons must not have an alpha channel.
    guard let context = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    ) else { fatalError("Could not create bitmap context") }

    let scale = CGFloat(size) / 1024
    context.scaleBy(x: scale, y: scale)
    context.setFillColor(color(cat.background))
    context.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))
    context.translateBy(x: 0, y: 1024)
    context.scaleBy(x: 1, y: -1)
    drawCat(cat, in: context)

    guard let image = context.makeImage(),
          let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
        fatalError("Could not encode PNG")
    }
    return png
}

func write(_ data: Data, to url: URL) {
    do {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
    } catch {
        fatalError("Could not write \(url.path): \(error)")
    }
}

func contentsJSON(_ image: String, iconSet: Bool, template: Bool = false) -> Data {
    let entry = iconSet
        ? #"{ "filename" : "\#(image)", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" }"#
        : #"{ "filename" : "\#(image)", "idiom" : "universal" }"#
    let properties = template ? #", "properties" : { "template-rendering-intent" : "template" }"# : ""
    return Data(#"{ "images" : [ \#(entry) ], "info" : { "author" : "xcode", "version" : 1 }\#(properties) }"#.utf8)
}

for cat in cats {
    let iconFile = "\(cat.iconSet).png"
    let iconDir = assets.appendingPathComponent("\(cat.iconSet).appiconset")
    write(render(cat, size: 1024), to: iconDir.appendingPathComponent(iconFile))
    write(contentsJSON(iconFile, iconSet: true), to: iconDir.appendingPathComponent("Contents.json"))

    let previewName = "AppIconPreview-\(cat.name)"
    let previewDir = assets.appendingPathComponent("\(previewName).imageset")
    write(render(cat, size: 512), to: previewDir.appendingPathComponent("\(previewName).png"))
    write(contentsJSON("\(previewName).png", iconSet: false), to: previewDir.appendingPathComponent("Contents.json"))
    print("Rendered \(cat.name)")
}

// MARK: - Pets

func roundedRect(_ rect: CGRect, _ radius: CGFloat, in context: CGContext) {
    context.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
    context.fillPath()
}

func circle(_ center: CGPoint, _ radius: CGFloat, in context: CGContext) {
    context.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
}

func mirrored(_ points: [CGPoint]) -> [CGPoint] {
    points.map { CGPoint(x: -$0.x, y: $0.y) }
}

/// Each pet is drawn around the origin, y down; the canvas is cropped to the silhouette afterwards.
let pets: [(name: String, draw: (CGContext) -> Void)] = [
    ("Cat", { context in
        // The orange icon's cat.
        context.translateBy(x: -512, y: -560)
        drawCat(cats[0], in: context, cutsEyes: true)
    }),
    ("Dog", { context in
        // Floppy ears hanging past the cheeks.
        for side: CGFloat in [-1, 1] {
            context.saveGState()
            context.translateBy(x: side * 290, y: -60)
            context.rotate(by: side * -0.28)
            roundedRect(CGRect(x: -85, y: -170, width: 170, height: 340), 85, in: context)
            context.restoreGState()
        }
        roundedRect(CGRect(x: -280, y: -250, width: 560, height: 500), 230, in: context)
        drawEyes(gap: 150, y: 20, height: 140, cut: true, in: context)
    }),
    ("Bird", { context in
        circle(.zero, 280, in: context)
        fillRounded([CGPoint(x: 230, y: -40), CGPoint(x: 400, y: 35), CGPoint(x: 230, y: 110)], roundness: 80, in: context)
        circle(CGPoint(x: -40, y: -300), 70, in: context)
        circle(CGPoint(x: 50, y: -320), 55, in: context)
        drawEyes(x: 40, gap: 130, y: -20, height: 130, cut: true, in: context)
    }),
    ("Turtle", { context in
        for x: CGFloat in [-300, 60] {
            roundedRect(CGRect(x: x, y: 80, width: 120, height: 160), 55, in: context)
        }
        roundedRect(CGRect(x: -420, y: -230, width: 620, height: 380), 190, in: context)
        circle(CGPoint(x: 300, y: -40), 160, in: context)
        drawEyes(x: 310, gap: 95, y: -50, height: 105, cut: true, in: context)
    }),
    ("Lion", { context in
        // A scalloped mane, a gap, then the face.
        for index in 0..<12 {
            let angle = CGFloat(index) / 12 * 2 * .pi
            circle(CGPoint(x: cos(angle) * 300, y: sin(angle) * 300), 120, in: context)
        }
        circle(.zero, 330, in: context)
        context.saveGState()
        context.setBlendMode(.clear)
        circle(.zero, 270, in: context)
        context.restoreGState()
        circle(.zero, 240, in: context)
        drawEyes(gap: 140, y: 10, height: 150, cut: true, in: context)
    }),
    ("Wolf", { context in
        let ear = [CGPoint(x: -290, y: -130), CGPoint(x: -250, y: -430), CGPoint(x: -80, y: -180)]
        fillRounded(ear, roundness: 50, in: context)
        fillRounded(mirrored(ear), roundness: 50, in: context)
        fillRounded([CGPoint(x: -290, y: -170), CGPoint(x: 290, y: -170), CGPoint(x: 210, y: 150),
                     CGPoint(x: 0, y: 290), CGPoint(x: -210, y: 150)], roundness: 140, in: context)
        drawEyes(gap: 150, y: -10, height: 140, cut: true, in: context)
    }),
    ("Fish", { context in
        fillRounded([CGPoint(x: 140, y: 0), CGPoint(x: 400, y: -180), CGPoint(x: 400, y: 180)], roundness: 70, in: context)
        fillRounded([CGPoint(x: -190, y: -170), CGPoint(x: -100, y: -260), CGPoint(x: 20, y: -170)], roundness: 60, in: context)
        roundedRect(CGRect(x: -360, y: -200, width: 580, height: 400), 200, in: context)
        drawEyes(x: -150, gap: 110, y: -20, height: 120, cut: true, in: context)
    })
]

/// Renders a pet in black on transparent, cropped to its silhouette.
func renderPet(_ draw: (CGContext) -> Void) -> Data {
    let canvas = 1400
    guard let context = CGContext(
        data: nil, width: canvas, height: canvas, bitsPerComponent: 8, bytesPerRow: canvas * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { fatalError("Could not create bitmap context") }

    context.translateBy(x: 0, y: CGFloat(canvas))
    context.scaleBy(x: 1, y: -1)
    context.translateBy(x: CGFloat(canvas) / 2, y: CGFloat(canvas) / 2)
    context.setFillColor(CGColor(gray: 0, alpha: 1))
    context.setStrokeColor(CGColor(gray: 0, alpha: 1))
    draw(context)

    // Crop to the opaque pixels.
    let pixels = context.data!.bindMemory(to: UInt8.self, capacity: canvas * canvas * 4)
    var minX = canvas, minY = canvas, maxX = 0, maxY = 0
    for y in 0..<canvas {
        for x in 0..<canvas where pixels[(y * canvas + x) * 4 + 3] > 0 {
            minX = min(minX, x); maxX = max(maxX, x)
            minY = min(minY, y); maxY = max(maxY, y)
        }
    }
    let bounds = CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    guard let image = context.makeImage()?.cropping(to: bounds) else { fatalError("Could not crop pet") }

    // Scale down: the widget shows pets at about 65–85pt tall.
    let scale = 300 / bounds.height
    let width = Int((bounds.width * scale).rounded()), height = 300
    guard let small = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { fatalError("Could not create bitmap context") }
    small.interpolationQuality = .high
    small.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

    guard let output = small.makeImage(),
          let png = NSBitmapImageRep(cgImage: output).representation(using: .png, properties: [:]) else {
        fatalError("Could not encode PNG")
    }
    return png
}

let petAssets = root.appendingPathComponent("Done Yet?/DesignSystem/Pets.xcassets")
for pet in pets {
    let dir = petAssets.appendingPathComponent("Pet\(pet.name).imageset")
    try? FileManager.default.removeItem(at: dir)
    write(renderPet(pet.draw), to: dir.appendingPathComponent("Pet\(pet.name).png"))
    write(contentsJSON("Pet\(pet.name).png", iconSet: false, template: true), to: dir.appendingPathComponent("Contents.json"))
    print("Rendered pet \(pet.name)")
}
