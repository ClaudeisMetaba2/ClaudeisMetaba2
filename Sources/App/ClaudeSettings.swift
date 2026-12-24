import Foundation

/// Adds and removes our lines in Claude Code's settings file. Everything else in the file stays as it was.
struct ClaudeSettings {
    enum Problem: Error { case notUnderstood }

    static let events = ["UserPromptSubmit", "PreToolUse", "Stop", "StopFailure", "Interrupt", "SessionEnd"]
    private static let mark = "\(AppInfo.name)/claude-hook"
    /// Does nothing if the helper has gone, so a half-removed app can't disturb Claude.
    static let command = "f=\"$HOME/Library/Application Support/\(mark)\"; [ ! -x \"$f\" ] || \"$f\" $PPID"

    let file: URL
    var now: () -> Date = Date.init

    /// Reads the file each time, because Claude Code and people change it too.
    var link: ClaudeLink {
        do {
            guard let settings = try read(), Self.hasAllOurs(settings) else { return .disconnected }
            return settings["disableAllHooks"] == .raw("true") ? .hooksOff : .connected
        } catch { return .unreadable }
    }

    func connect() throws {
        let current = try read() ?? .object([])
        if Self.hasAllOurs(current) { return }
        var settings = Self.removingOurs(current)
        var hooks = settings["hooks"] ?? .object([])
        let entry = OrderedJSON.object([
            .init(key: "\"type\"", value: .string("command")),
            .init(key: "\"command\"", value: .string(Self.command)),
            .init(key: "\"timeout\"", value: .raw("5")),
        ])
        for event in Self.events {
            hooks[event] = .array(Self.items(hooks[event]) + [.object([.init(key: "\"hooks\"", value: .array([entry]))])])
        }
        settings["hooks"] = hooks
        try write(settings)
    }

    func disconnect() throws {
        guard let settings = try read() else { return }
        let cleaned = Self.removingOurs(settings)
        if cleaned != settings { try write(cleaned) }
    }

    // MARK: Details

    private static func items(_ json: OrderedJSON?) -> [OrderedJSON] {
        if case .array(let items)? = json { return items }
        return []
    }

    private static func hasAllOurs(_ settings: OrderedJSON) -> Bool {
        events.allSatisfy { event in items(settings["hooks"]?[event]).contains { items($0["hooks"]).contains(where: isOurs) } }
    }

    private static func isOurs(_ hook: OrderedJSON) -> Bool {
        guard case .raw(let raw)? = hook["command"], let command = OrderedJSON.unquote(raw) else { return false }
        return command.contains(mark)
    }

    private static func removingOurs(_ settings: OrderedJSON) -> OrderedJSON {
        guard case .object(let events)? = settings["hooks"] else { return settings }
        var result = settings
        var changed = false
        let kept: [OrderedJSON.Member] = events.compactMap { member in
            let groups = items(member.value)
            guard groups.contains(where: { items($0["hooks"]).contains(where: isOurs) }) else { return member }
            changed = true
            let keptGroups: [OrderedJSON] = groups.compactMap { group in
                let hooks = items(group["hooks"])
                guard hooks.contains(where: isOurs) else { return group }
                let others = hooks.filter { !isOurs($0) }
                guard !others.isEmpty else { return nil }
                var copy = group
                copy["hooks"] = .array(others)
                return copy
            }
            return keptGroups.isEmpty ? nil : .init(key: member.key, value: .array(keptGroups))
        }
        if changed { result["hooks"] = kept.isEmpty ? nil : .object(kept) }
        return result
    }

    /// Nil when there is no settings file yet. Throws when the file isn't something we can safely edit.
    private func read() throws -> OrderedJSON? {
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        guard let text = try? String(contentsOf: file, encoding: .utf8) else { throw Problem.notUnderstood }
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return .object([]) }
        guard let settings = OrderedJSON.parse(text) else { throw Problem.notUnderstood }
        if let hooks = settings["hooks"] {
            guard case .object(let events) = hooks,
                  events.allSatisfy({ if case .array = $0.value { return true } else { return false } }) else { throw Problem.notUnderstood }
        }
        return settings
    }

    private func write(_ settings: OrderedJSON) throws {
        let files = FileManager.default
        let target = file.resolvingSymlinksInPath()
        var permissions: Any = 0o600
        if files.fileExists(atPath: target.path) {
            permissions = try files.attributesOfItem(atPath: target.path)[.posixPermissions] ?? permissions
            let stamp = DateFormatter()
            stamp.locale = Locale(identifier: "en_US_POSIX")
            stamp.dateFormat = "yyyyMMdd-HHmmss"
            let backup = target.path + ".backup-\(AppInfo.name.lowercased())-\(stamp.string(from: now()))"
            if !files.fileExists(atPath: backup) { try files.copyItem(atPath: target.path, toPath: backup) }
        }
        try Data(settings.text.utf8).write(to: target, options: .atomic)
        try files.setAttributes([.posixPermissions: permissions], ofItemAtPath: target.path)
    }
}
