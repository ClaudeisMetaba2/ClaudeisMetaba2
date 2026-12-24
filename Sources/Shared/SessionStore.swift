import Foundation

/// Reads the one-line records written by the claude-hook helper: "<state> <claude process id> <unix time>".
struct SessionStore {
    let directory: URL
    var isAlive: (Int32) -> Bool = { $0 <= 1 || kill($0, 0) == 0 || errno == EPERM }

    static func parse(id: String, line: String) -> (session: Session, pid: Int32)? {
        let parts = line.split(whereSeparator: { $0 == " " || $0 == "\n" })
        guard parts.count == 3, let state = SessionState(rawValue: String(parts[0])),
              let pid = Int32(parts[1]), let time = TimeInterval(parts[2]) else { return nil }
        return (Session(id: id, state: state, updated: Date(timeIntervalSince1970: time)), pid)
    }

    func load(now: Date = Date()) -> [Session] {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil,
                                                                  options: .skipsHiddenFiles)) ?? []
        return files.compactMap { file in
            guard let line = try? String(contentsOf: file, encoding: .utf8),
                  let record = Self.parse(id: file.lastPathComponent, line: line) else { return nil }
            if now.timeIntervalSince(record.session.updated) > 24 * 3600 {
                try? FileManager.default.removeItem(at: file)
                return nil
            }
            return isAlive(record.pid) ? record.session : nil
        }
    }
}
