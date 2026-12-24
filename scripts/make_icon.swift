// Draws the app icon (a cup on a dark tile) into an .iconset folder. Usage: make_icon <folder>
import AppKit

func draw(_ pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let scale = NSAffineTransform(); scale.scale(by: CGFloat(pixels) / 1024); scale.concat()
    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    NSGradient(starting: NSColor(red: 0.17, green: 0.18, blue: 0.27, alpha: 1), ending: NSColor(red: 0.09, green: 0.09, blue: 0.15, alpha: 1))!.draw(in: tile, angle: -90)
    let cream = NSColor(red: 0.98, green: 0.93, blue: 0.84, alpha: 1); cream.set()
    let cup = NSBezierPath()
    cup.move(to: NSPoint(x: 300, y: 560)); cup.line(to: NSPoint(x: 660, y: 560)); cup.line(to: NSPoint(x: 660, y: 450))
    cup.curve(to: NSPoint(x: 540, y: 330), controlPoint1: NSPoint(x: 660, y: 384), controlPoint2: NSPoint(x: 606, y: 330))
    cup.line(to: NSPoint(x: 420, y: 330))
    cup.curve(to: NSPoint(x: 300, y: 450), controlPoint1: NSPoint(x: 354, y: 330), controlPoint2: NSPoint(x: 300, y: 384))
    cup.close(); cup.fill()
    let handle = NSBezierPath(ovalIn: NSRect(x: 610, y: 410, width: 130, height: 120)); handle.lineWidth = 36; handle.stroke()
    NSBezierPath(roundedRect: NSRect(x: 270, y: 262, width: 420, height: 34), xRadius: 17, yRadius: 17).fill()
    NSColor(red: 0.95, green: 0.62, blue: 0.40, alpha: 1).set()
    for x in [400.0, 480, 560] {
        let steam = NSBezierPath(); steam.lineWidth = 28; steam.lineCapStyle = .round
        steam.move(to: NSPoint(x: x, y: 620))
        steam.curve(to: NSPoint(x: x, y: 760), controlPoint1: NSPoint(x: x + 46, y: 665), controlPoint2: NSPoint(x: x - 46, y: 715))
        steam.stroke()
    }
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try draw(size).write(to: folder.appendingPathComponent("icon_\(size)x\(size).png"))
    try draw(size * 2).write(to: folder.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
