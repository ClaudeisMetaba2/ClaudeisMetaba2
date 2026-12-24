import Foundation

enum HookAction: Equatable {
    case record(id: String, state: SessionState)
    case remove(id: String)
    case ignore
}

/// Turns one Claude Code hook message into what should be remembered about that session.
func hookAction(for message: Data) -> HookAction {
    guard let json = (try? JSONSerialization.jsonObject(with: message)) as? [String: Any],
          let id = json["session_id"] as? String, let event = json["hook_event_name"] as? String,
          !id.isEmpty, !id.hasPrefix("-"),
          id.unicodeScalars.allSatisfy({ $0.isASCII && (CharacterSet.alphanumerics.contains($0) || $0 == "-" || $0 == "_") })
    else { return .ignore }

    switch event {
    case "UserPromptSubmit", "PreToolUse":
        return .record(id: id, state: .working)
    case "Stop":
        // Work running in the cloud doesn't need this Mac.
        let tasks = (json["background_tasks"] as? [[String: Any]] ?? []).filter { $0["type"] as? String != "cloud session" }
        let wakeUps = json["session_crons"] as? [Any] ?? []
        return .record(id: id, state: tasks.isEmpty && wakeUps.isEmpty ? .idle : .background)
    case "StopFailure", "Interrupt":
        return .record(id: id, state: .idle)
    case "SessionEnd":
        return .remove(id: id)
    default:
        return .ignore
    }
}
