import AppKit
import IOKit

final class ActivityLog {
    private let file: URL
    private let stamp: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH:mm:ss"; return f
    }()
    init(file: URL) { self.file = file }

    var lines: [Substring] { ((try? String(contentsOf: file, encoding: .utf8)) ?? "").split(separator: "\n") }

    func write(_ text: String) {
        let all = lines.suffix(499) + ["\(stamp.string(from: Date()))  \(text)"]
        try? (all.joined(separator: "\n") + "\n").write(to: file, atomically: true, encoding: .utf8)
    }
}

/// The menu bar app. launchd runs it at login and restarts it after a crash.
final class MenuApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let setup: Setup
    private let power = MacPower()
    private let log: ActivityLog
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var controller: Controller!
    private var timer: Timer?
    private var sources: [DispatchSourceProtocol] = []
    private var lidNotifier: io_object_t = 0
    private var repairWindow: WelcomeWindow?
    private var removed = false

    init(setup: Setup) {
        self.setup = setup
        self.log = ActivityLog(file: setup.paths.log)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        try? FileManager.default.createDirectory(at: setup.paths.sessions, withIntermediateDirectories: true)
        try? setup.installHelper()   // picks up a new version after an update
        let store = SessionStore(directory: setup.paths.sessions)
        let saved: Mode = UserDefaults.standard.string(forKey: "mode") == "claude" ? .claude : .off
        controller = Controller(system: power, mode: saved, sessions: { store.load() }, log: { [log] in log.write($0) })
        log.write("started \(AppInfo.version), mode: \(saved)")

        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        item.menu = menu

        watchSessions()
        watchLid()
        watchSignals()
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in self?.refresh() }
        let timer = Timer(timeInterval: 10, repeats: true) { [weak self] _ in self?.refresh() }
        timer.tolerance = 2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        refresh()
    }

    func applicationWillTerminate(_ notification: Notification) { if !removed { controller.shutdown() } }

    // MARK: Things that trigger a check

    /// Reacts at once when Claude starts, so closing the lid right after sending a prompt is safe.
    private func watchSessions() {
        let folder = open(setup.paths.sessions.path, O_EVTONLY)
        guard folder >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: folder, eventMask: .write, queue: .main)
        source.setEventHandler { [weak self] in self?.refresh() }
        source.resume()
        sources.append(source)
    }

    private func watchLid() {
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        IONotificationPortSetDispatchQueue(port, .main)
        let me = Unmanaged.passUnretained(self).toOpaque()
        IOServiceAddInterestNotification(port, power.rootDomain, kIOGeneralInterest, { me, _, _, _ in
            guard let me else { return }
            Unmanaged<MenuApp>.fromOpaque(me).takeUnretainedValue().refresh()
        }, me, &lidNotifier)
    }

    /// Logout, shutdown and removal end the app with a signal.
    private func watchSignals() {
        for number in [SIGTERM, SIGINT, SIGHUP] {
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
            source.setEventHandler { [weak self] in
                if let self, !self.removed { self.controller.shutdown() }
                exit(0)
            }
            source.resume()
            sources.append(source)
        }
    }

    private func refresh() {
        guard !removed else { return }
        controller.tick()
        updateIcon()
    }

    // MARK: Menu

    private func updateIcon() {
        let symbol: String
        if problem != nil { symbol = "exclamationmark.triangle" }
        else if controller.decision.hold { symbol = "cup.and.saucer.fill" }
        else if controller.mode == .off { symbol = "moon.zzz" }
        else { symbol = "cup.and.saucer" }
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "\(AppInfo.name). \(statusText)")
        image?.isTemplate = true
        item.button?.image = image
        item.button?.toolTip = "\(AppInfo.name). \(statusText)"
    }

    private var statusText: String { problem ?? MenuText.status(controller.decision.reason) }

    /// Something the user has to fix. Claude's lines can disappear later, for example when an old settings file is put back.
    private var problem: String? {
        if controller.needsSetup { return "Can't control sleep: setup needs fixing" }
        guard controller.mode == .claude, !controller.decision.hold else { return nil }
        return MenuText.problem(setup.claudeLink)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        refresh()
        MenuText.fill(menu, status: statusText, mode: controller.mode, needsSetup: problem != nil, target: self, actions: .init(
            fix: #selector(fixSetup), off: #selector(chooseOff), claude: #selector(chooseClaude), always: #selector(chooseHours(_:)),
            help: #selector(openHelp), copyLog: #selector(copyLog), remove: #selector(removeApp), quit: #selector(quit)))
    }

    private func choose(_ mode: Mode) {
        controller.setMode(mode)
        UserDefaults.standard.set(controller.restingMode == .claude ? "claude" : "off", forKey: "mode")
        updateIcon()
    }

    @objc private func chooseOff() { choose(.off) }
    @objc private func chooseHours(_ sender: NSMenuItem) {
        choose(.always(until: sender.tag == 0 ? nil : Date().addingTimeInterval(Double(sender.tag) * 3600)))
    }
    @objc private func chooseClaude() {
        choose(.claude)
        switch setup.connectClaude() {
        case .connected: updateIcon()
        case .notInstalled:
            tell("Claude Code isn't on this Mac yet", "Install it and use it once, then choose While Claude works again. Until then, use Always on.")
        case .hooksOff:
            tell("Claude Code's hooks are turned off", "The app needs them to see when Claude is working. Until they're on again, use Always on. Choose Help for what to do.")
        case .disconnected, .unreadable:
            tell("Claude Code's settings file couldn't be changed", "It has something in it the app doesn't understand, so it was left alone. Until it's fixed, use Always on. Choose Help for what to do.")
        }
    }

    @objc private func fixSetup() {
        repairWindow = WelcomeWindow(setup: setup, stage: .ready) { [weak self] in self?.repairWindow = nil; self?.refresh() }
        repairWindow?.show()
    }
    @objc private func openHelp() { NSWorkspace.shared.open(AppInfo.guide) }

    /// Holds nothing private: times, modes and reasons only.
    @objc private func copyLog() {
        let report = "\(AppInfo.name) \(AppInfo.version), macOS \(ProcessInfo.processInfo.operatingSystemVersionString)\n"
            + "Mac: \(runForOutput("/usr/sbin/sysctl", ["-n", "hw.model"]))Permission: \(setup.hasPermission), Claude: \(setup.claudeLink)\n\n"
            + log.lines.suffix(200).joined(separator: "\n") + "\n"
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(report, forType: .string)
        tell("Activity log copied", "Paste it into a message to whoever is helping you. It shows when the app kept your Mac awake and why. It has nothing from your Claude conversations.")
    }

    @objc private func removeApp() {
        let alert = NSAlert()
        alert.messageText = "Remove \(AppInfo.name)?"
        alert.informativeText = "This takes out the app, its permission and its lines in Claude Code's settings. Your Mac will sleep normally again. You'll be asked for your Mac password."
        alert.addButton(withTitle: "Remove")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            let clean = try setup.remove()
            removed = true
            tell("\(AppInfo.name) is removed", clean ? "Your Mac sleeps normally again."
                : "Your Mac sleeps normally again. Claude Code's settings file couldn't be read, so a few harmless lines mentioning \(AppInfo.name) are still in it.")
            setup.stop()
            exit(0)
        } catch Setup.Problem.cancelled {
        } catch {
            tell("The app wasn't removed", "macOS didn't accept the password step, so nothing was changed.")
        }
    }
    @objc private func quit() { NSApp.terminate(nil) }

    private func tell(_ title: String, _ text: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}
