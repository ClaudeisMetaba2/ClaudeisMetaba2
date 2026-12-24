import AppKit

/// Started from Finder: shows the welcome window, or hands over to the menu bar app.
final class FirstOpen: NSObject, NSApplicationDelegate {
    private var welcome: WelcomeWindow?
    private let setup: Setup
    private let stage: WelcomeStage
    init(setup: Setup, stage: WelcomeStage) { self.setup = setup; self.stage = stage }

    func applicationDidFinishLaunching(_ notification: Notification) {
        welcome = WelcomeWindow(setup: setup, stage: stage) { NSApp.terminate(nil) }
        welcome?.show()
    }
}

let app = NSApplication.shared
let setup = Setup()
let delegate: NSApplicationDelegate

if ProcessInfo.processInfo.environment["XPC_SERVICE_NAME"] == AppInfo.id {
    // launchd runs the menu bar app, so there is only ever one, and a crash can't leave the Mac stuck awake.
    delegate = MenuApp(setup: setup)
    app.setActivationPolicy(.accessory)
} else {
    let stage: WelcomeStage
    if !Setup.isInApplications() { stage = .moveToApplications }
    else if !setup.isComplete { stage = .ready }
    else if setup.isRunning { stage = .alreadyRunning }
    else { exit(setup.start() ? 0 : 1) }
    delegate = FirstOpen(setup: setup, stage: stage)
    app.setActivationPolicy(.regular)
}
app.delegate = delegate
app.run()
