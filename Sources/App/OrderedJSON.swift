import Foundation

/// JSON that keeps its key order and the exact text of every value,
/// so editing someone's settings file changes only what we add or remove.
indirect enum OrderedJSON: Equatable {
    struct Member: Equatable { var key: String; var value: OrderedJSON }   // key is the raw text, with quotes
    case object([Member])
    case array([OrderedJSON])
    case raw(String)

    /// Returns nil unless the text is valid JSON with an object at the top.
    static func parse(_ text: String) -> OrderedJSON? {
        guard (try? JSONSerialization.jsonObject(with: Data(text.utf8))) is [String: Any] else { return nil }
        var parser = Parser(bytes: Array(text.utf8))
        let value = parser.value()
        if case .object = value { return value }
        return nil
    }

    static func string(_ text: String) -> OrderedJSON { .raw(quote(text)) }

    static func quote(_ text: String) -> String {
        var out = "\""
        for c in text.unicodeScalars {
            switch c {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\t": out += "\\t"
            case _ where c.value < 0x20: out += String(format: "\\u%04x", c.value)
            default: out.unicodeScalars.append(c)
            }
        }
        return out + "\""
    }

    static func unquote(_ raw: String) -> String? {
        (try? JSONSerialization.jsonObject(with: Data(raw.utf8), options: .fragmentsAllowed)) as? String
    }

    subscript(key: String) -> OrderedJSON? {
        get {
            guard case .object(let members) = self else { return nil }
            return members.first { Self.unquote($0.key) == key }?.value
        }
        set {
            guard case .object(var members) = self else { return }
            let index = members.firstIndex { Self.unquote($0.key) == key }
            switch (index, newValue) {
            case (let i?, let value?): members[i].value = value
            case (let i?, nil): members.remove(at: i)
            case (nil, let value?): members.append(Member(key: Self.quote(key), value: value))
            case (nil, nil): break
            }
            self = .object(members)
        }
    }

    var text: String { render(indent: "") + "\n" }

    private func render(indent: String) -> String {
        let deeper = indent + "  "
        switch self {
        case .raw(let text): return text
        case .array(let items):
            if items.isEmpty { return "[]" }
            return "[\n" + items.map { deeper + $0.render(indent: deeper) }.joined(separator: ",\n") + "\n\(indent)]"
        case .object(let members):
            if members.isEmpty { return "{}" }
            return "{\n" + members.map { "\(deeper)\($0.key): \($0.value.render(indent: deeper))" }.joined(separator: ",\n") + "\n\(indent)}"
        }
    }

    /// Only ever sees text that JSONSerialization has already accepted.
    private struct Parser {
        let bytes: [UInt8]
        var at = 0

        init(bytes: [UInt8]) { self.bytes = bytes }

        private mutating func skipSpace() {
            while at < bytes.count, [0x20, 0x09, 0x0A, 0x0D].contains(bytes[at]) { at += 1 }
        }
        private mutating func take(_ c: Character) -> Bool {
            skipSpace()
            guard at < bytes.count, bytes[at] == c.asciiValue! else { return false }
            at += 1
            return true
        }
        private func slice(from start: Int) -> String { String(decoding: bytes[start..<at], as: UTF8.self) }

        private mutating func stringToken() -> String {
            skipSpace()
            let start = at
            at += 1
            while at < bytes.count, bytes[at] != UInt8(ascii: "\"") { at += bytes[at] == UInt8(ascii: "\\") ? 2 : 1 }
            at = min(at + 1, bytes.count)
            return slice(from: start)
        }

        mutating func value() -> OrderedJSON {
            if take("{") {
                var members: [Member] = []
                while !take("}"), at < bytes.count {
                    _ = take(",")
                    let key = stringToken()
                    _ = take(":")
                    members.append(Member(key: key, value: value()))
                }
                return .object(members)
            }
            if take("[") {
                var items: [OrderedJSON] = []
                while !take("]"), at < bytes.count {
                    _ = take(",")
                    items.append(value())
                }
                return .array(items)
            }
            skipSpace()
            if at < bytes.count, bytes[at] == UInt8(ascii: "\"") { return .raw(stringToken()) }
            let start = at
            while at < bytes.count, ![0x20, 0x09, 0x0A, 0x0D, 0x2C, 0x5D, 0x7D].contains(bytes[at]) { at += 1 }
            return .raw(slice(from: start))
        }
    }
}
