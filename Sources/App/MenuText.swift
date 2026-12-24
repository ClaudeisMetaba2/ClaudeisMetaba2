import AppKit

/// What the menu says. Kept apart from the app so the guide's pictures use the same menu.
enum MenuText {
    struct Actions { var fix, off, claude, always, help, copyLog, remove, quit: Selector? }

    static func status(_ reason: Reason) -> String {
        switch reason {
        case .off: return "Normal sleep"
        case .claudeIdle: return "Normal sleep: Claude isn't working"
        case .claudeWorking(let n): return n == 1 ? "Staying awake: Claude is working" : "Staying awake: Claude is working in \(n) sessions"
        case .claudeJustFinished: return "Staying awake: Claude just finished"
        case .always(nil): return "Staying awake until you turn it off"
        case .always(let until?): return "Staying awake until \(until.formatted(date: .omitted, time: .shortened))"
        case .lowBattery(let percent): return "Normal sleep: battery is at \(percent)%"
        case .tooHot: return "Normal sleep: the Mac is too hot"
        }
    }

    /// Why the app can't tell when Claude is working, or nil when it can.
    static func problem(_ link: ClaudeLink) -> String? {
        switch link {
        case .connected, .notInstalled: return nil
        case .disconnected: return "Can't see Claude: setup needs fixing"
        case .hooksOff: return "Can't see Claude: its hooks are turned off"
        case .unreadable: return "Can't see Claude: its settings file has a mistake"
        }
    }

    static func fill(_ menu: NSMenu, status: String, mode: Mode, needsSetup: Bool, target: AnyObject?, actions: Actions) {
        func add(_ title: String, _ action: Selector?, on: Bool = false, tag: Int = 0, to menu: NSMenu) {
            let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            entry.target = target
            entry.state = on ? .on : .off
            entry.tag = tag
        }
        menu.removeAllItems()
        menu.addItem(withTitle: status, action: nil, keyEquivalent: "").isEnabled = false
        if needsSetup { add("Fix setup…", actions.fix, to: menu) }
        menu.addItem(.separator())
        add("Off", actions.off, on: mode == .off, to: menu)
        add("While Claude works", actions.claude, on: mode == .claude, to: menu)

        let always = NSMenuItem(title: "Always on", action: nil, keyEquivalent: "")
        let choices = NSMenu()
        choices.autoenablesItems = false
        var forever = false
        if case .always(let until) = mode { always.state = .on; forever = until == nil }
        add("For 1 hour", actions.always, tag: 1, to: choices)
        add("For 2 hours", actions.always, tag: 2, to: choices)
        add("Until I turn it off", actions.always, on: forever, to: choices)
        always.submenu = choices
        menu.addItem(always)

        menu.addItem(.separator())
        add("Help", actions.help, to: menu)
        add("Copy activity log", actions.copyLog, to: menu)
        add("Remove \(AppInfo.name)…", actions.remove, to: menu)
        menu.addItem(.separator())
        add("Quit", actions.quit, to: menu)
    }
}
