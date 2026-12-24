import Foundation

enum Mode: Equatable {
    case off
    case claude
    case always(until: Date?)
}

enum SessionState: String { case working, background, idle }

struct Session: Equatable {
    let id: String
    let state: SessionState
    let updated: Date
}

struct Battery: Equatable {
    var percent: Int?
    var onBattery: Bool
}

enum Heat { case normal, serious, critical }

enum Reason: Equatable {
    case off
    case claudeWorking(sessions: Int)
    case claudeJustFinished
    case claudeIdle
    case always(until: Date?)
    case lowBattery(Int)
    case tooHot
}

struct Decision: Equatable {
    let hold: Bool
    let reason: Reason
}

/// Decides whether the Mac should be kept awake. No side effects, so every rule can be tested.
struct Policy {
    static let workingLimit: TimeInterval = 30 * 60
    static let backgroundLimit: TimeInterval = 6 * 3600
    static let grace: TimeInterval = 5 * 60
    static let batteryFloor = 20
    static let batteryResume = 25
    static let heatDelay: TimeInterval = 2 * 60
    /// A record further in the future than this is from before the clock was changed.
    static let clockSlack: TimeInterval = 5 * 60

    private var lastActive: Date?
    private var batteryTripped = false
    private var heatTripped = false
    private var seriousSince: Date?

    static func isActive(_ s: Session, now: Date) -> Bool {
        let age = now.timeIntervalSince(s.updated)
        if age < -clockSlack { return false }
        switch s.state {
        case .working: return age < workingLimit
        case .background: return age < backgroundLimit
        case .idle: return false
        }
    }

    /// `lidShut` means the lid is closed and no external display is in use.
    mutating func decide(now: Date, mode: Mode, sessions: [Session], battery: Battery, heat: Heat, lidShut: Bool = false) -> Decision {
        updateBattery(battery)
        updateHeat(heat, now: now, lidShut: lidShut)

        let active = sessions.filter { Self.isActive($0, now: now) }.count
        if active > 0 { lastActive = now }

        let wanted: Decision
        switch mode {
        case .off:
            return Decision(hold: false, reason: .off)
        case .always(let until):
            wanted = Decision(hold: true, reason: .always(until: until))
        case .claude:
            if active > 0 {
                wanted = Decision(hold: true, reason: .claudeWorking(sessions: active))
            } else if let last = lastActive, now.timeIntervalSince(last) < Self.grace {
                wanted = Decision(hold: true, reason: .claudeJustFinished)
            } else {
                return Decision(hold: false, reason: .claudeIdle)
            }
        }
        if batteryTripped { return Decision(hold: false, reason: .lowBattery(battery.percent ?? 0)) }
        if heatTripped { return Decision(hold: false, reason: .tooHot) }
        return wanted
    }

    private mutating func updateBattery(_ b: Battery) {
        guard b.onBattery, let percent = b.percent else { batteryTripped = false; return }
        if percent < Self.batteryFloor { batteryTripped = true }
        if percent >= Self.batteryResume { batteryTripped = false }
    }

    private mutating func updateHeat(_ heat: Heat, now: Date, lidShut: Bool) {
        switch heat {
        case .normal:
            seriousSince = nil
            // macOS wakes briefly by itself. In a closed bag that would start the heating again, so wait for the lid.
            if !lidShut { heatTripped = false }
        case .serious:
            let since = seriousSince ?? now
            seriousSince = since
            if now.timeIntervalSince(since) >= Self.heatDelay { heatTripped = true }
        case .critical:
            heatTripped = true
        }
    }
}
