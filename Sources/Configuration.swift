import Cocoa

struct Config: Codable { var threshold: Float?; var manipulators: [Manipulator] }
struct Manipulator: Codable { var from: From; var to: [To] }
struct From: Codable { var gesture: String }
struct To: Codable { var key_code: String; var modifiers: [String]? }

// Karabiner key_code names → macOS virtual keycodes (ANSI layout, kVK_*)
let KEY_CODES: [String: CGKeyCode] = [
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
let MOD_FLAGS: [String: CGEventFlags] = [
    "command": .maskCommand, "option": .maskAlternate, "shift": .maskShift, "control": .maskControl,
]
let GESTURES = ["three_finger_swipe_left", "three_finger_swipe_right", "three_finger_swipe_up", "three_finger_swipe_down"]

enum ConfigurationError: Error {
    case invalidShortcuts
}

typealias Actions = [String: [(key: CGKeyCode, flags: CGEventFlags)]]

func loadConfiguration(_ url: URL) throws -> (Actions, Float) {
    let config = try JSONDecoder().decode(Config.self, from: Data(contentsOf: url))
    let threshold = config.threshold ?? 0.08
    var actions = Actions()
    for m in config.manipulators {
        guard GESTURES.contains(m.from.gesture) else { err("three-finger-tabs: unknown gesture '\(m.from.gesture)' — skipping manipulator"); continue }
        var seq = [(key: CGKeyCode, flags: CGEventFlags)]()
        var bad: String?
        outer: for t in m.to {
            guard let key = KEY_CODES[t.key_code] else { bad = "key_code '\(t.key_code)'"; break }
            var flags = CGEventFlags()
            for mod in t.modifiers ?? [] {
                var base = mod
                for p in ["left_", "right_"] where base.hasPrefix(p) { base = String(base.dropFirst(p.count)) }
                guard let f = MOD_FLAGS[base] else { bad = "modifier '\(mod)'"; break outer }
                flags.insert(f)
            }
            seq.append((key, flags))
        }
        if let b = bad { err("three-finger-tabs: unknown \(b) in '\(m.from.gesture)' — skipping manipulator"); continue }
        actions[m.from.gesture] = seq
    }
    guard !actions.isEmpty, threshold > 0 else { throw ConfigurationError.invalidShortcuts }
    return (actions, threshold)
}
