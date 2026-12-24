import AppKit

/// Installs and removes everything outside the app itself.
struct Setup {
    enum Problem: Error, Equatable {
        case cancelled
        case permissionRefused(String)
        case failed(String)
    }

    var paths = Paths()
    var userID = getuid()

    private var job: String { "gui/\(userID)/\(AppInfo.id)" }
    var claude: ClaudeSettings { ClaudeSettings(file: paths.claudeSettings) }
    var claudeInstalled: Bool { FileManager.default.fileExists(atPath: paths.claudeFolder.path) }
    var claudeLink: ClaudeLink { claudeInstalled ? claude.link : .notInstalled }

    // MARK: Permission

    static let allowedCommands = "/usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1"
    /// Lets this user run exactly these two commands without a password, and nothing else.
    var rule: String { "#\(userID) ALL=(root) NOPASSWD: \(Self.allowedCommands)" }

    /// Reads the rule itself: asking sudo about one command says yes to any administrator.
    var hasPermission: Bool {
        let list = runForOutput("/usr/bin/sudo", ["-k", "-n", "-l"]).split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return list.contains("NOPASSWD: \(Self.allowedCommands)")
    }

    var grantCommand: String {
        """
        t=$(/usr/bin/mktemp) && printf '%s\\n' '\(rule)' > "$t" && /usr/sbin/visudo -cqf "$t" && /bin/mkdir -p /etc/sudoers.d \
        && /usr/bin/install -m 0440 -o root -g wheel "$t" \(AppInfo.permissionFile); r=$?; /bin/rm -f "$t"; exit $r
        """
    }
    /// Takes the permission away first, so nothing can turn lid sleep off again after it's restored.
    var revokeCommand: String { "/bin/rm -f \(AppInfo.permissionFile); /usr/bin/pmset -a disablesleep 0" }

    /// Shows the standard macOS password window. The app never sees the password.
    private func runAsAdministrator(_ command: String, why: String) throws {
        func quoted(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\"" }
        var error: NSDictionary?
        NSAppleScript(source: "do shell script \(quoted(command)) with prompt \(quoted(why)) with administrator privileges")?.executeAndReturnError(&error)
        guard let error else { return }
        if error[NSAppleScript.errorNumber] as? Int == -128 { throw Problem.cancelled }
        throw Problem.permissionRefused(error[NSAppleScript.errorMessage] as? String ?? "Unknown error")
    }

    // MARK: Set up

    static func isInApplications(_ app: URL = Bundle.main.bundleURL) -> Bool {
        app.deletingLastPathComponent().path == "/Applications"
    }

    var isComplete: Bool {
        FileManager.default.fileExists(atPath: paths.loginItem.path)
            && FileManager.default.isExecutableFile(atPath: paths.hookHelper.path) && hasPermission
    }

    /// Returns how Claude Code is connected. Everything else works even if it isn't.
    func install() throws -> ClaudeLink {
        if !hasPermission {
            try runAsAdministrator(grantCommand, why: "\(AppInfo.name) needs permission to turn lid sleep on and off.")
            guard hasPermission else { throw Problem.permissionRefused("macOS didn't accept the permission. Your company may manage this Mac.") }
        }
        do {
            try installHelper()
            try writeLoginItem()
        } catch { throw Problem.failed(error.localizedDescription) }
        return connectClaude()
    }

    /// Copies the helper out of the app, so Claude's settings keep working if the app is moved or updated.
    func installHelper(from source: URL = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/claude-hook")) throws {
        try FileManager.default.createDirectory(at: paths.sessions, withIntermediateDirectories: true)
        let helper = try Data(contentsOf: source)
        if (try? Data(contentsOf: paths.hookHelper)) != helper { try helper.write(to: paths.hookHelper, options: .atomic) }
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: paths.hookHelper.path)
    }

    func connectClaude() -> ClaudeLink {
        guard claudeInstalled else { return .notInstalled }
        do { try claude.connect(); return claude.link } catch { return .unreadable }
    }

    func writeLoginItem(app: URL = Bundle.main.bundleURL) throws {
        let item: [String: Any] = [
            "Label": AppInfo.id,
            "ProgramArguments": [app.appendingPathComponent("Contents/MacOS/\(AppInfo.name)").path],
            "RunAtLoad": true,
            // Restart after a crash, so the lid switch is never left on. Quitting is respected.
            "KeepAlive": ["SuccessfulExit": false],
            "LimitLoadToSessionType": "Aqua",
            "ProcessType": "Interactive",
        ]
        try FileManager.default.createDirectory(at: paths.loginItem.deletingLastPathComponent(), withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: item, format: .xml, options: 0).write(to: paths.loginItem, options: .atomic)
    }

    var isRunning: Bool { runForOutput("/bin/launchctl", ["print", job]).contains("state = running") }

    /// Starts the menu bar app, or does nothing if it is already running.
    func start() -> Bool {
        run("/bin/launchctl", ["bootstrap", "gui/\(userID)", paths.loginItem.path])
        return run("/bin/launchctl", ["kickstart", job]) == 0
    }

    // MARK: Remove

    /// Asks for the password first, so cancelling leaves everything as it was. Returns false if Claude's settings need a look by hand.
    func remove() throws -> Bool {
        try runAsAdministrator(revokeCommand, why: "\(AppInfo.name) will give back its permission and be removed.")
        var claudeCleaned = true
        do { try claude.disconnect() } catch { claudeCleaned = false }
        try? FileManager.default.removeItem(at: paths.loginItem)
        try? FileManager.default.removeItem(at: paths.support)
        UserDefaults.standard.removePersistentDomain(forName: AppInfo.id)
        try? FileManager.default.trashItem(at: Bundle.main.bundleURL, resultingItemURL: nil)
        return claudeCleaned
    }

    /// Ends the running app, so it must come last.
    func stop() { run("/bin/launchctl", ["bootout", job]) }
}
