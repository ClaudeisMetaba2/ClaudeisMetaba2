import Foundation

enum AppInfo {
    static let name = "ClaudeisMetaba2"
    static let version = "0.3"
    static let id = "io.github.claudeismetaba2"
    static let guide = URL(string: "https://github.com/ClaudeisMetaba2/ClaudeisMetaba2#readme")!
    static let permissionFile = "/etc/sudoers.d/claudeismetaba2"
}

/// Every place on the Mac the app writes to, apart from the permission file.
struct Paths {
    var home = FileManager.default.homeDirectoryForCurrentUser
    var support: URL { home.appendingPathComponent("Library/Application Support/\(AppInfo.name)") }
    var sessions: URL { support.appendingPathComponent("sessions") }
    var log: URL { support.appendingPathComponent("activity.log") }
    var hookHelper: URL { support.appendingPathComponent("claude-hook") }
    var loginItem: URL { home.appendingPathComponent("Library/LaunchAgents/\(AppInfo.id).plist") }
    var claudeFolder: URL { home.appendingPathComponent(".claude") }
    var claudeSettings: URL { claudeFolder.appendingPathComponent("settings.json") }
}
