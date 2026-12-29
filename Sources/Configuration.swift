import Cocoa

// Karabiner key_code names → macOS virtual keycodes (ANSI layout, kVK_*)
private let keyCodes: [String: CGKeyCode] = [
    "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9,
    "b": 11, "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17, "o": 31, "u": 32,
    "i": 34, "p": 35, "l": 37, "j": 38, "k": 40, "n": 45, "m": 46,
    "1": 18, "2": 19, "3": 20, "4": 21, "5": 23, "6": 22, "7": 26, "8": 28, "9": 25, "0": 29,
    "open_bracket": 33, "close_bracket": 30,
    "return_or_enter": 36, "escape": 53, "tab": 48, "spacebar": 49, "delete_or_backspace": 51,
    "left_arrow": 123, "right_arrow": 124, "down_arrow": 125, "up_arrow": 126,
    "page_up": 116, "page_down": 121, "home": 115, "end": 119,
    "f1": 122, "f2": 120, "f3": 99, "f4": 118, "f5": 96, "f6": 97, "f7": 98, "f8": 100,
    "f9": 101, "f10": 109, "f11": 103, "f12": 111,
]
// CGEventFlags can't distinguish left/right, so "left_command" == "command"
private let modifierFlags: [String: CGEventFlags] = [
    "command": .maskCommand, "option": .maskAlternate, "shift": .maskShift, "control": .maskControl,
]

struct ConfigurationError: Error, CustomStringConvertible {
    let description: String
    init(_ message: String) { description = message }
}

// Synthesized Decodable silently ignores typos like "modifers", which can
// change a shortcut into a bare key. Check keys at each level before decoding.
private struct Field: CodingKey {
    let stringValue: String
    var intValue: Int? { nil }
    init(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { nil }
}

private func path(_ keys: [CodingKey]) -> String {
    keys.reduce("config") { prefix, key in
        if let index = key.intValue { return "\(prefix)[\(index)]" }
        return "\(prefix).\(key.stringValue)"
    }
}

extension Decoder {
    fileprivate func fields<Key: CodingKey>(_ type: Key.Type) throws -> KeyedDecodingContainer<Key> {
        let raw = try container(keyedBy: Field.self)
        for key in raw.allKeys where Key(stringValue: key.stringValue) == nil {
            throw ConfigurationError("\(path(codingPath)): unknown property '\(key.stringValue)'")
        }
        return try container(keyedBy: type)
    }
}

private struct Config: Decodable {
    let threshold: Float
    let manipulators: [Manipulator]
    enum Key: String, CodingKey { case description, threshold, manipulators }

    init(from decoder: Decoder) throws {
        let fields = try decoder.fields(Key.self)
        if fields.contains(.description) { _ = try fields.decode(String.self, forKey: .description) }
        threshold = fields.contains(.threshold) ? try fields.decode(Float.self, forKey: .threshold) : 0.08
        guard threshold.isFinite, threshold > 0, threshold < 1 else {
            throw ConfigurationError("threshold must be greater than 0 and less than 1")
        }
        manipulators = try fields.decode([Manipulator].self, forKey: .manipulators)
        guard !manipulators.isEmpty else { throw ConfigurationError("manipulators cannot be empty") }
    }
}

private struct Manipulator: Decodable {
    let gesture: Direction
    let sequence: [Shortcut]
    enum Key: String, CodingKey { case type, from, to }
    enum Source: String, CodingKey { case gesture }

    init(from decoder: Decoder) throws {
        let fields = try decoder.fields(Key.self)
        if fields.contains(.type), try fields.decode(String.self, forKey: .type) != "basic" {
            throw ConfigurationError("\(path(decoder.codingPath)).type must be 'basic'")
        }
        let source = try fields.superDecoder(forKey: .from).fields(Source.self)
        let name = try source.decode(String.self, forKey: .gesture)
        guard let direction = Direction.allCases.first(where: { $0.gestureName == name }) else {
            throw ConfigurationError("\(path(decoder.codingPath)): unknown gesture '\(name)'")
        }
        gesture = direction
        sequence = try fields.decode([Shortcut].self, forKey: .to)
        guard !sequence.isEmpty else { throw ConfigurationError("\(gesture.gestureName).to cannot be empty") }
    }
}

struct Shortcut: Decodable {
    let key: CGKeyCode
    let flags: CGEventFlags
    let display: String
    enum Key: String, CodingKey { case key_code, modifiers }

    init(from decoder: Decoder) throws {
        let fields = try decoder.fields(Key.self)
        let name = try fields.decode(String.self, forKey: .key_code)
        guard let code = keyCodes[name] else {
            throw ConfigurationError("\(path(decoder.codingPath)): unknown key_code '\(name)'")
        }
        key = code
        var mask = CGEventFlags()
        let modifiers =
            fields.contains(.modifiers) ? try fields.decode([String].self, forKey: .modifiers) : []
        for modifier in modifiers {
            let prefix = ["left_", "right_"].first { modifier.hasPrefix($0) } ?? ""
            let base = String(modifier.dropFirst(prefix.count))
            guard let flag = modifierFlags[base] else {
                throw ConfigurationError("\(path(decoder.codingPath)): unknown modifier '\(modifier)'")
            }
            mask.insert(flag)
        }
        flags = mask
        let symbols: [(CGEventFlags, String)] = [
            (.maskControl, "⌃"), (.maskAlternate, "⌥"), (.maskCommand, "⌘"), (.maskShift, "⇧"),
        ]
        let label =
            ["open_bracket": "[", "close_bracket": "]"][name] ?? (name.count == 1 ? name.uppercased() : name)
        display = symbols.filter { mask.contains($0.0) }.map { $0.1 }.joined() + label
    }
}

typealias Actions = [Direction: [Shortcut]]

func loadConfiguration(_ url: URL) throws -> (Actions, Float) {
    let config: Config
    do {
        config = try JSONDecoder().decode(Config.self, from: Data(contentsOf: url))
    } catch DecodingError.keyNotFound(let key, let context) {
        throw ConfigurationError("\(path(context.codingPath)): missing '\(key.stringValue)'")
    } catch DecodingError.typeMismatch(_, let context),
        DecodingError.valueNotFound(_, let context),
        DecodingError.dataCorrupted(let context)
    {
        throw ConfigurationError(
            "\(path(context.codingPath)): invalid JSON or value. \(context.debugDescription)")
    }
    var actions = Actions()
    for mapping in config.manipulators {
        guard actions[mapping.gesture] == nil else {
            throw ConfigurationError("duplicate gesture '\(mapping.gesture.gestureName)'")
        }
        actions[mapping.gesture] = mapping.sequence
    }
    return (actions, config.threshold)
}
