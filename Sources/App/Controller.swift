import Foundation

protocol PowerSystem: AnyObject {
    func sleepDisabled() -> Bool
    /// Flips the lid switch and returns whether macOS confirms the new value.
    func setSleepDisabled(_ on: Bool) -> Bool
    func lidClosed() -> Bool
    /// False when an external display is in use, because a closed lid is normal then.
    func lidCausesSleep() -> Bool
    func battery() -> Battery
    func heat() -> Heat
    func sleepNow()
    func screenOff()
    func screenOn()
}

/// Applies the policy to the Mac: the lid switch, the screen and sleep.
final class Controller {
    private let system: PowerSystem
    private let loadSessions: () -> [Session]
    private let now: () -> Date
    private let log: (String) -> Void

    private var policy = Policy()
    private var lidWasClosed = false
    private var retryAfter: Date?
    private var busy = false
    private var checkAgain = false
    private(set) var mode: Mode
    /// The mode to return to when "Always on" ends.
    private(set) var restingMode: Mode
    private(set) var decision = Decision(hold: false, reason: .off)
    private(set) var needsSetup = false

    init(system: PowerSystem, mode: Mode, sessions: @escaping () -> [Session],
         now: @escaping () -> Date = Date.init, log: @escaping (String) -> Void = { _ in }) {
        self.system = system
        self.mode = mode
        if case .always = mode { restingMode = .off } else { restingMode = mode }
        self.loadSessions = sessions
        self.now = now
        self.log = log
        self.lidWasClosed = system.lidClosed()
    }

    func setMode(_ new: Mode) {
        mode = new
        if case .always = new {} else { restingMode = new }
        retryAfter = nil
        log("mode: \(new)")
        tick()
    }

    /// Runs one check at a time. An event that arrives during a check causes one more afterwards.
    func tick() {
        if busy { checkAgain = true; return }
        busy = true
        defer { busy = false }
        repeat {
            checkAgain = false
            check()
        } while checkAgain
    }

    private func check() {
        let time = now()
        if case .always(let until?) = mode, time >= until {
            mode = restingMode
            log("always on ended, mode: \(mode)")
        }
        let next = policy.decide(now: time, mode: mode, sessions: loadSessions(),
                                 battery: system.battery(), heat: system.heat())
        if next != decision { log("\(next.hold ? "awake" : "normal sleep"): \(next.reason)") }
        decision = next

        let lid = system.lidClosed()
        let wasHeld = system.sleepDisabled()
        let applied = apply(next.hold, current: wasHeld, time: time)

        if applied, lid, system.lidCausesSleep() {
            if next.hold && !lidWasClosed {
                log("lid closed, screen off")
                system.screenOff()
            } else if wasHeld && !next.hold {
                log("lid is closed, going to sleep")
                system.sleepNow()
            }
        } else if !lid && lidWasClosed && wasHeld {
            log("lid opened, screen on")
            system.screenOn()
        }
        lidWasClosed = lid
    }

    /// Puts normal sleep back before the app goes away.
    func shutdown() {
        if system.sleepDisabled() {
            log("closing, normal sleep restored: \(system.setSleepDisabled(false))")
        }
    }

    private func apply(_ hold: Bool, current: Bool, time: Date) -> Bool {
        if current == hold { needsSetup = false; return true }
        if let retry = retryAfter, time < retry { return false }
        let ok = system.setSleepDisabled(hold)
        needsSetup = !ok
        retryAfter = ok ? nil : time.addingTimeInterval(60)
        if !ok { log("could not change the lid switch") }
        return ok
    }
}
