import Foundation

// A test that never ends is a failure too.
setvbuf(stdout, nil, _IONBF, 0)
signal(SIGALRM) { _ in print("FAIL: a test got stuck"); exit(1) }
alarm(60)

var failures = 0, checks = 0
func check(_ ok: Bool, _ what: String) {
    checks += 1
    if !ok { failures += 1; print("FAIL: \(what)") }
}

let t0 = Date(timeIntervalSince1970: 1_800_000_000)
let minute: TimeInterval = 60
let plugged = Battery(percent: 80, onBattery: false)
func battery(_ p: Int) -> Battery { Battery(percent: p, onBattery: true) }
func session(_ s: SessionState, _ at: Date = t0, id: String = "a") -> Session { Session(id: id, state: s, updated: at) }

// MARK: Policy
do {
    var p = Policy()
    let d = p.decide(now: t0, mode: .off, sessions: [session(.working)], battery: plugged, heat: .normal)
    check(d == Decision(hold: false, reason: .off), "Off never keeps awake, even while Claude works")
}
do {
    var p = Policy()
    func at(_ m: Double, _ s: [Session]) -> Decision {
        p.decide(now: t0 + m * minute, mode: .claude, sessions: s, battery: battery(80), heat: .normal)
    }
    check(at(0, []) == Decision(hold: false, reason: .claudeIdle), "no sessions: normal sleep")
    check(at(1, [session(.working), session(.background, id: "b")]).reason == .claudeWorking(sessions: 2), "two sessions counted")
    check(at(2, [session(.idle)]) == Decision(hold: true, reason: .claudeJustFinished), "grace after finishing")
    check(at(5.9, [session(.idle)]).hold, "still awake just inside 5 minutes")
    check(!at(6.1, [session(.idle)]).hold, "normal sleep after 5 minutes")
}
do {
    check(Policy.isActive(session(.working), now: t0 + 29 * minute), "working at 29 min")
    check(!Policy.isActive(session(.working), now: t0 + 31 * minute), "silent for 31 min is finished")
    check(Policy.isActive(session(.background), now: t0 + 359 * minute), "background at 5h59")
    check(!Policy.isActive(session(.background), now: t0 + 361 * minute), "background limit is 6h")
    check(Policy.isActive(session(.working), now: t0 - 1 * minute), "a small clock correction doesn't matter")
    check(!Policy.isActive(session(.working), now: t0 - 60 * minute), "a record from the future doesn't count: the clock was changed")
}
do {
    var p = Policy()
    func at(_ b: Battery) -> Decision { p.decide(now: t0, mode: .claude, sessions: [session(.working)], battery: b, heat: .normal) }
    check(at(battery(20)).hold, "20% is allowed")
    check(at(battery(19)) == Decision(hold: false, reason: .lowBattery(19)), "19% lets it sleep")
    check(!at(battery(24)).hold, "stays released until 25%")
    check(at(battery(25)).hold, "resumes at 25%")
    check(!at(battery(10)).hold, "10% lets it sleep")
    check(at(Battery(percent: 10, onBattery: false)).hold, "charging resumes at any level")
    check(at(Battery(percent: nil, onBattery: true)).hold, "unknown battery level doesn't block")
}
do {
    var p = Policy()
    func at(_ m: Double, _ h: Heat) -> Decision {
        p.decide(now: t0 + m * minute, mode: .always(until: nil), sessions: [], battery: plugged, heat: h)
    }
    check(at(0, .serious).hold, "brief heat tolerated")
    check(at(1.9, .serious).hold, "under 2 minutes of heat tolerated")
    check(at(2, .serious) == Decision(hold: false, reason: .tooHot), "2 minutes of heat lets it sleep")
    check(at(3, .normal).hold, "resumes once cool")
    check(!at(4, .critical).hold, "critical heat acts at once")
    check(!at(5, .serious).hold, "still released while cooling from critical")
}

// MARK: SessionStore
do {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("claude-awake-\(UUID().uuidString)")
    try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    func put(_ name: String, _ text: String) { try! text.write(to: dir.appendingPathComponent(name), atomically: true, encoding: .utf8) }
    put("live", "working 100 1800000000\n")
    put("dead", "working 200 1800000000\n")
    put("junk", "hello")
    put("empty", "")
    put("old", "background 100 1799000000\n")
    put(".tmp", "working 100 1800000000\n")
    let store = SessionStore(directory: dir, isAlive: { $0 == 100 })
    check(store.load(now: t0) == [session(.working, id: "live")], "only the live, valid session is read")
    check(!FileManager.default.fileExists(atPath: dir.appendingPathComponent("old").path), "day-old records are cleaned up")
    check(SessionStore(directory: dir.appendingPathComponent("missing")).load().isEmpty, "missing folder is fine")
    check(SessionStore(directory: dir).isAlive(getpid()), "own process is alive")
    check(!SessionStore(directory: dir).isAlive(999_999), "unknown process is not alive")
}

// MARK: Controller
final class FakeMac: PowerSystem {
    var disabled = false, lid = false, causesSleep = true, permitted = true, slow = false
    var level = Battery(percent: 80, onBattery: true), temperature = Heat.normal
    var actions: [String] = []
    /// Real commands take a moment, and a lid or Claude event can arrive while one is running.
    var duringCommand: () -> Void = {}
    func sleepDisabled() -> Bool { disabled }
    func setSleepDisabled(_ on: Bool) -> Bool { actions.append(on ? "hold" : "release"); duringCommand(); if permitted { disabled = on }; return permitted && !slow }
    func lidClosed() -> Bool { lid }
    func lidCausesSleep() -> Bool { causesSleep }
    func battery() -> Battery { level }
    func heat() -> Heat { temperature }
    func sleepNow() { actions.append("sleep"); duringCommand() }
    func screenOff() { actions.append("screen off"); duringCommand() }
    func screenOn() { actions.append("screen on") }
}
final class Rig {
    let mac = FakeMac(); var time = t0; var sessions: [Session] = []
    lazy var app = Controller(system: mac, mode: .claude, sessions: { [unowned self] in self.sessions }, now: { [unowned self] in self.time })
    func step(_ minutes: Double = 0) -> [String] { time += minutes * minute; mac.actions = []; app.tick(); return mac.actions }
}
do {
    let r = Rig(); r.sessions = [session(.working)]
    check(r.step() == ["hold"], "holds when Claude starts")
    check(r.step() == [], "does nothing when nothing changed")
    r.mac.lid = true
    check(r.step() == ["screen off"], "lid closes: screen off, stays awake")
    check(r.step() == [], "screen off only once")
    r.sessions = [session(.idle)]
    check(r.step(1) == [], "grace period keeps it awake")
    check(r.step(6) == ["release", "sleep"], "after grace, sleeps with the lid closed")
    check(r.step() == [], "sleeps only once")
}
do {
    let r = Rig(); r.sessions = [session(.working)]; _ = r.step(); r.mac.lid = true; _ = r.step(); r.mac.lid = false
    check(r.step() == ["screen on"], "lid opens: screen on")
    r.sessions = []
    check(r.step(6) == ["release"], "lid open: releases without forcing sleep")
}
do {
    let r = Rig(); r.sessions = [session(.working)]; r.mac.causesSleep = false; _ = r.step(); r.mac.lid = true
    check(r.step() == [], "external display: leaves the screens alone")
    r.sessions = []
    check(r.step(6) == ["release"], "external display: never forces sleep")
}
do {
    let r = Rig(); r.sessions = [session(.working)]; r.mac.causesSleep = false; r.mac.lid = true; _ = r.step(); r.mac.causesSleep = true
    check(r.step() == ["screen off"], "external display unplugged with the lid closed: screen off")
    check(r.step() == [], "and only once")
    r.mac.lid = false
    check(r.step() == ["screen on"], "then the lid opens: screen on")
}
do {
    let r = Rig(); r.app.setMode(.always(until: nil)); r.mac.lid = true; _ = r.step(); r.mac.temperature = .critical
    check(r.step() == ["release", "sleep"], "too hot with the lid closed: sleeps")
    r.mac.temperature = .normal
    check(r.step(5) == [], "cooled down with the lid still closed: stays asleep, it may be in a bag")
    r.mac.lid = false
    check(r.step() == ["hold"], "lid opened after cooling down: stays awake again")
}
do {
    let r = Rig(); r.app.setMode(.always(until: nil)); r.mac.causesSleep = false; r.mac.lid = true; _ = r.step(); r.mac.temperature = .critical; _ = r.step()
    r.mac.temperature = .normal
    check(r.step(5) == ["hold"], "cooled down at a desk with an external display: carries on")
}
do {
    let r = Rig(); r.sessions = [session(.working)]; _ = r.step(); r.mac.lid = true; _ = r.step(); r.sessions = []; r.mac.slow = true
    check(r.step(6) == ["release"], "macOS confirms late: doesn't sleep before it's sure")
    r.mac.slow = false
    check(r.step(0.2) == ["sleep"], "then sleeps at the next check")
    check(r.step(0.2) == [], "and only once")
}
do {
    let r = Rig(); r.sessions = [session(.working)]; _ = r.step(); r.mac.lid = true; _ = r.step(); r.sessions = []; r.mac.slow = true; _ = r.step(6)
    r.mac.slow = false; r.mac.lid = false; _ = r.step(0.2); r.mac.lid = true
    check(r.step(0.2) == [], "lid opened meanwhile: the late sleep is forgotten")
}
do {
    let r = Rig(); r.sessions = [session(.working)]; _ = r.step(); r.sessions = []; r.mac.slow = true; _ = r.step(6)
    r.mac.slow = false; _ = r.step(0.1); r.sessions = [session(.working, r.time)]
    check(r.step(0.1) == ["hold"], "a late confirmation doesn't delay the next change")
}
do {
    let r = Rig(); r.sessions = [session(.working)]; _ = r.step(); r.mac.lid = true; _ = r.step(); r.mac.level = battery(19)
    check(r.step() == ["release", "sleep"], "low battery with lid closed: sleeps")
}
do {
    let r = Rig(); _ = r.step(); r.mac.actions = []
    r.app.setMode(.always(until: t0 + 60 * minute))
    check(r.mac.actions == ["hold"], "Always on holds at once")
    check(r.step(59) == [], "Always on lasts the hour")
    check(r.step(2) == ["release"], "Always on ends")
    check(r.app.mode == .claude, "then returns to the previous mode")
    r.app.setMode(.off); r.sessions = [session(.working, r.time)]
    check(r.step() == [], "Off ignores Claude")
}
do {
    let r = Rig(); r.mac.disabled = true
    check(r.step() == ["release"], "a switch left on by a crash is turned off at start")
}
do {
    let r = Rig(); r.mac.permitted = false; r.sessions = [session(.working)]
    check(r.step() == ["hold"] && r.app.needsSetup, "missing permission is reported")
    check(r.step() == [], "doesn't hammer when permission is missing")
    r.mac.permitted = true
    check(r.step(1.1) == ["hold"] && !r.app.needsSetup, "recovers once permission exists")
    r.mac.actions = []; r.app.shutdown()
    check(r.mac.actions == ["release"] && !r.mac.disabled, "quitting restores normal sleep")
}

do {
    let r = Rig(); r.sessions = [session(.working)]; _ = r.step()
    var events = 0
    r.mac.duringCommand = { if events < 3 { events += 1; r.app.tick() } }
    r.mac.lid = true
    check(r.step() == ["screen off"], "an event during a command doesn't turn the screen off twice")
    r.sessions = []; events = 0
    check(r.step(6) == ["release", "sleep"], "an event during a command doesn't sleep twice")
}

// MARK: Claude's hook messages
do {
    func act(_ json: String) -> HookAction { hookAction(for: Data(json.utf8)) }
    check(act(#"{"session_id":"s1","hook_event_name":"UserPromptSubmit","prompt":"say \"background_tasks\":[1]"}"#) == .record(id: "s1", state: .working), "a prompt starts work")
    check(act(#"{"session_id":"s1","hook_event_name":"PreToolUse"}"#) == .record(id: "s1", state: .working), "a tool call is work")
    check(act(#"{"session_id":"s1","hook_event_name":"Stop"}"#) == .record(id: "s1", state: .idle), "stopping ends work")
    check(act(#"{"session_id":"s1","hook_event_name":"Stop","background_tasks":[{"type":"shell"}]}"#) == .record(id: "s1", state: .background), "a background task is noticed")
    check(act(#"{"session_id":"s1","hook_event_name":"Stop","background_tasks":[{"type":"cloud session"}]}"#) == .record(id: "s1", state: .idle), "cloud work doesn't need this Mac")
    check(act(#"{"session_id":"s1","hook_event_name":"Stop","session_crons":[{"id":"c"}]}"#) == .record(id: "s1", state: .background), "a scheduled wake-up is noticed")
    check(act(#"{"session_id":"s1","hook_event_name":"Interrupt"}"#) == .record(id: "s1", state: .idle), "an interrupt ends work")
    check(act(#"{"session_id":"s1","hook_event_name":"StopFailure"}"#) == .record(id: "s1", state: .idle), "an error ends work")
    check(act(#"{"session_id":"s1","hook_event_name":"SessionEnd"}"#) == .remove(id: "s1"), "closing a session forgets it")
    for bad in ["", "not json", "{}", "[]", #"{"session_id":"../evil","hook_event_name":"Stop"}"#, #"{"session_id":"-x","hook_event_name":"Stop"}"#,
                #"{"session_id":"سهر","hook_event_name":"Stop"}"#, #"{"session_id":"s1","hook_event_name":"Other"}"#] {
        check(act(bad) == .ignore, "ignored: \(bad)")
    }
}

// MARK: Claude's settings file
do {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("settings-\(UUID().uuidString)")
    try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let file = dir.appendingPathComponent("settings.json")
    let settings = ClaudeSettings(file: file, now: { t0 })
    func put(_ s: String) { try! s.write(to: file, atomically: true, encoding: .utf8) }
    func get() -> String { (try? String(contentsOf: file, encoding: .utf8)) ?? "" }
    func ours() -> Int { get().components(separatedBy: "claude-hook").count - 1 }

    let original = """
    {
      "zebra": 1.50,
      "path": "a\\/b \\u00e9 قهوة",
      "hooks": {
        "Stop": [
          {
            "matcher": "",
            "hooks": [
              {
                "type": "command",
                "command": "echo \\"hi\\" [,]"
              }
            ]
          }
        ],
        "Notification": []
      },
      "apple": {},
      "big": 12345678901234567890
    }

    """
    put(original)
    try! FileManager.default.setAttributes([.posixPermissions: 0o640], ofItemAtPath: file.path)
    check(settings.link == .disconnected, "not connected at first")
    try! settings.connect(); try! settings.connect()
    check(settings.link == .connected && ours() == 6, "connecting twice adds each line once")
    check(get().contains("\"zebra\": 1.50,\n  \"path\": \"a\\/b \\u00e9 قهوة\""), "other settings keep their order and exact text")
    check((try! FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions]) as! Int == 0o640, "file permissions kept")
    let backups = try! FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.contains(".backup-") }
    check(backups.count == 1 && (try! String(contentsOf: dir.appendingPathComponent(backups[0]), encoding: .utf8)) == original, "the original is backed up")
    let parsed = try! JSONSerialization.jsonObject(with: Data(get().utf8)) as! [String: Any]
    let stop = (parsed["hooks"] as! [String: Any])["Stop"] as! [[String: Any]]
    check(stop.count == 2 && ((stop[1]["hooks"] as! [[String: Any]])[0]["command"] as! String) == ClaudeSettings.command, "existing hooks stay, ours is added after")
    try! settings.disconnect()
    check(get() == original, "disconnecting restores the file exactly")

    for broken in ["{ \"a\": 1, // note\n }", "[1]", "{\"hooks\": []}", "{\"hooks\": {\"Stop\": {}}}", "{\"a\":",
                   // Apple's JSON reader accepts an extra comma. Claude Code doesn't.
                   #"{"model": "opus",}"#, #"{"permissions": {"allow": ["Bash(ls)",]}}"#, #"{"hooks": {"Stop": [{"hooks": []},]}}"#,
                   #"{"a": [{"b": 1,}], "c": [{"d": "e"}]}"#, #"{"hooks":[{"k":1,}],"x":{"a":[1,"b"],"c":"d"}}"#] {
        put(broken)
        check((try? settings.connect()) == nil && get() == broken, "left alone: \(broken)")
        check((try? settings.disconnect()) == nil && get() == broken, "left alone when removing: \(broken)")
    }
    put(#"{"disableAllHooks": true}"#); try! settings.connect()
    check(settings.link == .hooksOff, "not connected while Claude's hooks are turned off")
    let once = get(); try! settings.connect(); check(get() == once && ours() == 6, "and our lines are still added only once")
    put(#"{"disableAllHooks": false}"#); try! settings.connect(); check(settings.link == .connected, "hooks explicitly left on is fine")
    put("{}"); check(settings.link == .disconnected, "notices when an old settings file is put back")
    put("{oops"); check(settings.link == .unreadable, "notices a settings file with a mistake")
    put(""); try! settings.connect(); check(ours() == 6, "an empty file works")
    try! FileManager.default.removeItem(at: file); try! settings.connect(); check(ours() == 6, "a missing file is created")
    try! settings.disconnect(); check(get() == "{}\n", "nothing of ours is left behind")

    let real = dir.appendingPathComponent("dotfiles.json"), link = dir.appendingPathComponent("link.json")
    try! "{}".write(to: real, atomically: true, encoding: .utf8)
    try! FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)
    try! ClaudeSettings(file: link).connect()
    check((try? FileManager.default.destinationOfSymbolicLink(atPath: link.path)) != nil && ClaudeSettings(file: real).link == .connected, "a linked settings file stays a link")
}

// MARK: Setup files
do {
    let home = FileManager.default.temporaryDirectory.appendingPathComponent("home-\(UUID().uuidString)")
    try! FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: home) }
    let setup = Setup(paths: Paths(home: home), userID: 501)
    check(setup.rule == "#501 ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1", "the permission covers two commands only")
    let rule = home.appendingPathComponent("rule"); try! (setup.rule + "\n").write(to: rule, atomically: true, encoding: .utf8)
    check(run("/usr/sbin/visudo", ["-cqf", rule.path]) == 0, "macOS accepts the permission file")
    check(run("/bin/sh", ["-n", "-c", setup.grantCommand]) == 0 && run("/bin/sh", ["-n", "-c", setup.revokeCommand]) == 0, "admin commands are valid")
    // Stand-ins for the real commands: at the moment sleep is restored, can the app still turn it off again?
    let permission = home.appendingPathComponent("permission").path, pmset = home.appendingPathComponent("pmset").path, seen = home.appendingPathComponent("seen")
    try! "#!/bin/sh\n[ -e '\(permission)' ] && echo still allowed > '\(seen.path)' || echo \"$@\" > '\(seen.path)'\n".write(toFile: pmset, atomically: true, encoding: .utf8)
    try! "x".write(toFile: permission, atomically: true, encoding: .utf8)
    run("/bin/chmod", ["+x", pmset])
    run("/bin/sh", ["-c", setup.revokeCommand.replacingOccurrences(of: "/usr/bin/pmset", with: pmset).replacingOccurrences(of: AppInfo.permissionFile, with: permission)])
    check((try? String(contentsOf: seen, encoding: .utf8)) == "-a disablesleep 0\n", "removing takes the permission away before it restores sleep")
    check(setup.claudeLink == .notInstalled && setup.connectClaude() == .notInstalled, "Claude Code missing is not an error")
    check(!FileManager.default.fileExists(atPath: setup.paths.claudeFolder.path), "and no Claude folder is invented")
    let other = Setup(paths: Paths(home: home.appendingPathComponent("other")), userID: 501)
    try! FileManager.default.createDirectory(at: other.paths.claudeFolder, withIntermediateDirectories: true)
    check(other.claudeLink == .disconnected && other.connectClaude() == .connected, "setup connects Claude Code")
    try! "{oops".write(to: other.paths.claudeSettings, atomically: true, encoding: .utf8)
    check(other.connectClaude() == .unreadable, "setup says when Claude's settings can't be changed")
    let app = URL(fileURLWithPath: "/Applications/\(AppInfo.name).app")
    try! setup.writeLoginItem(app: app)
    check(run("/usr/bin/plutil", ["-lint", "-s", setup.paths.loginItem.path]) == 0, "the login item is valid")
    let helper = home.appendingPathComponent("helper"); try! Data("x".utf8).write(to: helper)
    try! setup.installHelper(from: helper)
    check(FileManager.default.isExecutableFile(atPath: setup.paths.hookHelper.path), "the helper can run")
    check(Setup.isInApplications(app), "Applications is the right place")
    check(!Setup.isInApplications(URL(fileURLWithPath: "/Volumes/X/A.app")) && !Setup.isInApplications(URL(fileURLWithPath: "/private/var/folders/x/AppTranslocation/y/d/A.app")), "the disk image and Downloads are not")
}

// MARK: Menu
do {
    check(MenuText.problem(.connected) == nil && MenuText.problem(.notInstalled) == nil, "no warning when Claude is connected or isn't on this Mac")
    let warnings = [ClaudeLink.disconnected, .hooksOff, .unreadable].compactMap(MenuText.problem)
    check(Set(warnings).count == 3 && warnings.allSatisfy { $0.hasPrefix("Can't see Claude: ") }, "a different warning for each way Claude can be cut off")
}

print("\(checks - failures) of \(checks) checks passed")
exit(failures == 0 ? 0 : 1)
