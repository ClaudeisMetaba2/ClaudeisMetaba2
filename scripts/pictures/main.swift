// Makes the guide's pictures from the app's own window, menu and icons. Usage: make_pictures <folder> [--all]
// --all also makes the windows the guide doesn't show.
import AppKit
import SwiftUI

// make_pictures --clean <picture> only cleans one picture, such as a screenshot someone sent.
let cleaning = CommandLine.arguments[1] == "--clean"
let folder = cleaning ? URL(fileURLWithPath: CommandLine.arguments[2]).deletingLastPathComponent() : URL(fileURLWithPath: CommandLine.arguments[1])

/// The backdrop behind every picture, so white windows stand out on a white page and on a dark one.
let backdrop = NSColor(red: 0.90, green: 0.91, blue: 0.94, alpha: 1)

/// Looks like the window in front, whatever else is open while the pictures are made.
final class FrontWindow: NSWindow {
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
}

func picture(_ stage: WelcomeStage, _ file: String) {
    let view = WelcomeView(model: WelcomeModel(stage: stage)).environment(\.controlActiveState, .key)
    let window = FrontWindow(contentViewController: NSHostingController(rootView: view))
    window.title = AppInfo.name
    window.styleMask = [.titled, .closable]
    window.appearance = NSAppearance(named: .aqua)
    window.setFrameOrigin(NSPoint(x: 200, y: 300))
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
    RunLoop.main.run(until: Date().addingTimeInterval(0.6))
    capture(["-o", "-l\(window.windowNumber)"], file)
    window.orderOut(nil)
    addBackdrop(file)
}

/// Draws on a canvas measured in points, at twice the pixels, and saves it.
func save(_ size: NSSize, _ file: String, _ draw: () -> Void) {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2), bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    try! rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(file))
}

/// Screenshots carry details of the screen they were taken on. Drawing the picture again leaves those behind.
func clean(_ file: String) {
    let shot = NSBitmapImageRep(data: try! Data(contentsOf: folder.appendingPathComponent(file)))!
    let size = NSSize(width: Double(shot.pixelsWide) / 2, height: Double(shot.pixelsHigh) / 2)
    save(size, file) { shot.draw(in: NSRect(origin: .zero, size: size)) }
}

func addBackdrop(_ file: String) {
    let shot = NSBitmapImageRep(data: try! Data(contentsOf: folder.appendingPathComponent(file)))!
    let inner = NSRect(x: 30, y: 30, width: shot.pixelsWide / 2, height: shot.pixelsHigh / 2)
    save(NSSize(width: inner.width + 60, height: inner.height + 60), file) {
        backdrop.setFill()
        NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: inner.width + 60, height: inner.height + 60), xRadius: 14, yRadius: 14).fill()
        let shadow = NSShadow()
        shadow.shadowBlurRadius = 18; shadow.shadowOffset = NSSize(width: 0, height: -5)
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
        shadow.set()
        let image = NSImage(size: inner.size); image.addRepresentation(shot)
        image.draw(in: inner)
    }
}

/// The menu bar icons. The names must match updateIcon in MenuApp.swift.
func iconPicture(_ symbol: String, _ file: String) {
    let size = NSSize(width: 36, height: 28)
    save(size, file) {
        backdrop.setFill()
        NSBezierPath(roundedRect: NSRect(origin: .zero, size: size), xRadius: 6, yRadius: 6).fill()
        let style = NSImage.SymbolConfiguration(pointSize: 14, weight: .regular).applying(.init(paletteColors: [.black]))
        let icon = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)!.withSymbolConfiguration(style)!
        icon.draw(in: NSRect(x: (size.width - icon.size.width) / 2, y: (size.height - icon.size.height) / 2, width: icon.size.width, height: icon.size.height))
    }
}

func capture(_ options: [String], _ file: String) {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
    p.arguments = ["-x"] + options + [folder.appendingPathComponent(file).path]
    try! p.run(); p.waitUntilExit()
}

/// Opens the real menu for a moment, over a plain background and away from the pointer, and takes a picture of that area.
func menuPicture(_ file: String) {
    let screen = NSScreen.main!.frame
    let area = NSRect(x: NSEvent.mouseLocation.x < screen.midX ? screen.maxX - 460 : 40, y: 380, width: 340, height: 296)
    let paper = NSWindow(contentRect: area, styleMask: .borderless, backing: .buffered, defer: false)
    paper.backgroundColor = backdrop
    paper.level = .floating
    paper.appearance = NSAppearance(named: .aqua)
    paper.orderFrontRegardless()
    let menu = NSMenu()
    menu.autoenablesItems = false
    menu.appearance = NSAppearance(named: .aqua)
    MenuText.fill(menu, status: MenuText.status(.claudeWorking(sessions: 1)), mode: .claude, needsSetup: false, target: nil,
                  actions: .init(fix: nil, off: nil, claude: nil, always: nil, help: nil, copyLog: nil, remove: nil, quit: nil))
    let timer = Timer(timeInterval: 0.7, repeats: false) { _ in
        capture(["-R\(Int(area.minX)),\(Int(screen.maxY - area.maxY)),\(Int(area.width)),\(Int(area.height))"], file)
        menu.cancelTracking()
    }
    RunLoop.main.add(timer, forMode: .eventTracking)
    menu.popUp(positioning: nil, at: NSPoint(x: area.minX + 31, y: area.maxY - 30), in: nil)
    paper.orderOut(nil)
}

if cleaning { clean(URL(fileURLWithPath: CommandLine.arguments[2]).lastPathComponent); exit(0) }

let app = NSApplication.shared
app.setActivationPolicy(.regular)
app.finishLaunching()
picture(.ready, "welcome.png")
for (symbol, file) in [("moon.zzz", "icon-off.png"), ("cup.and.saucer", "icon-idle.png"), ("cup.and.saucer.fill", "icon-awake.png"), ("exclamationmark.triangle", "icon-fix.png")] {
    iconPicture(symbol, file)
}
if CommandLine.arguments.contains("--all") {
    picture(.finished(claudeInstalled: true, claudeConnected: true), "finished.png")
    picture(.moveToApplications, "move.png"); picture(.alreadyRunning, "running.png")
    picture(.finished(claudeInstalled: true, claudeConnected: false), "not-connected.png")
    picture(.failed("The permission wasn't given, so nothing was changed.\n\nmacOS didn't accept the permission. Your company may manage this Mac."), "failed.png")
}
// A click anywhere closes the menu early, so try a few times.
let menuFile = folder.appendingPathComponent("menu.png")
try? FileManager.default.removeItem(at: menuFile)
for _ in 1...6 where !FileManager.default.fileExists(atPath: menuFile.path) {
    NSApp.activate(ignoringOtherApps: true)
    RunLoop.main.run(until: Date().addingTimeInterval(0.4))
    menuPicture("menu.png")
}
guard FileManager.default.fileExists(atPath: menuFile.path) else {
    print("The menu kept closing before its picture was taken. Run this again and leave the mouse alone.")
    exit(1)
}
clean("menu.png")
