// Run by Claude Code when it starts, uses a tool or stops. Writes one short record for the app to read.
// It must never get in Claude's way: it prints nothing and always succeeds.
// Usage: claude-hook <Claude's process id>, with the hook's JSON on standard input.
import Foundation

let testFolder = ProcessInfo.processInfo.environment["CLAUDEISMETABA2_SESSIONS"]
let folder = testFolder.map { URL(fileURLWithPath: $0) } ?? Paths().sessions
let claude = CommandLine.arguments.count > 1 ? Int32(CommandLine.arguments[1]) ?? 0 : 0

switch hookAction(for: FileHandle.standardInput.readDataToEndOfFile()) {
case .record(let id, let state):
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let line = "\(state.rawValue) \(claude) \(Int(Date().timeIntervalSince1970))\n"
    // Written next to the folder and then moved in, so the app never sees an unfinished record.
    let draft = folder.deletingLastPathComponent().appendingPathComponent(".\(id).\(getpid())")
    guard (try? Data(line.utf8).write(to: draft)) != nil else { break }
    if rename(draft.path, folder.appendingPathComponent(id).path) != 0 { unlink(draft.path) }
case .remove(let id):
    try? FileManager.default.removeItem(at: folder.appendingPathComponent(id))
case .ignore:
    break
}
exit(0)
