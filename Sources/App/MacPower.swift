import Foundation
import IOKit
import IOKit.ps
import IOKit.pwr_mgt

@discardableResult
func run(_ path: String, _ arguments: [String]) -> Int32 {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: path)
    process.arguments = arguments
    process.standardInput = FileHandle.nullDevice
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    // waitUntilExit() would keep handling events meanwhile, so wait without it.
    let done = DispatchSemaphore(value: 0)
    process.terminationHandler = { _ in done.signal() }
    do { try process.run() } catch { return -1 }
    done.wait()
    return process.terminationStatus
}

func runForOutput(_ path: String, _ arguments: [String]) -> String {
    let process = Process()
    let pipe = Pipe()
    process.executableURL = URL(fileURLWithPath: path)
    process.arguments = arguments
    process.standardInput = FileHandle.nullDevice
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    do { try process.run() } catch { return "" }
    return String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
}

/// The real Mac.
final class MacPower: PowerSystem {
    let rootDomain = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))

    private func flag(_ name: String) -> Bool {
        IORegistryEntryCreateCFProperty(rootDomain, name as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? Bool ?? false
    }

    func sleepDisabled() -> Bool { flag("SleepDisabled") }
    func lidClosed() -> Bool { flag("AppleClamshellState") }
    func lidCausesSleep() -> Bool { flag("AppleClamshellCausesSleep") }

    func setSleepDisabled(_ on: Bool) -> Bool {
        // The permission rule allows exactly these two commands, nothing else.
        run("/usr/bin/sudo", ["-n", "/usr/bin/pmset", "-a", "disablesleep", on ? "1" : "0"])
        for _ in 0..<20 {
            if sleepDisabled() == on { return true }
            usleep(50_000)
        }
        return false
    }

    func battery() -> Battery {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else {
            return Battery(percent: nil, onBattery: false)
        }
        for source in list {
            guard let d = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  d[kIOPSTypeKey] as? String == kIOPSInternalBatteryType else { continue }
            return Battery(percent: d[kIOPSCurrentCapacityKey] as? Int,
                           onBattery: d[kIOPSPowerSourceStateKey] as? String == kIOPSBatteryPowerValue)
        }
        return Battery(percent: nil, onBattery: false)
    }

    func heat() -> Heat {
        switch ProcessInfo.processInfo.thermalState {
        case .critical: return .critical
        case .serious: return .serious
        default: return .normal
        }
    }

    func sleepNow() { run("/usr/bin/pmset", ["sleepnow"]) }
    func screenOff() { run("/usr/bin/pmset", ["displaysleepnow"]) }
    func screenOn() {
        var id = IOPMAssertionID(0)
        IOPMAssertionDeclareUserActivity("\(AppInfo.name): lid opened" as CFString, kIOPMUserActiveLocal, &id)
    }
}
