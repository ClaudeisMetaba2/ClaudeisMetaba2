/// Whether Claude Code is telling the app when it works.
enum ClaudeLink: Equatable {
    case connected
    case notInstalled
    /// Our lines aren't in Claude Code's settings.
    case disconnected
    /// Claude Code's settings turn every hook off, ours included.
    case hooksOff
    /// The settings file has a mistake in it or can't be changed.
    case unreadable
}
