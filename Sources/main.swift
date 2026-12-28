// Derived from firedev/threefinger v1.2.0 (MIT, see LICENSE).
// Local edition: gate the service until approved, filter continuous scroll only,
// and avoid tab shortcuts on four-finger gestures. No update or networking code.
import Cocoa
let home = FileManager.default.homeDirectoryForCurrentUser
let base = home.appendingPathComponent("Library/Application Support/ThreefingerLocal")
let statusFile = base.appendingPathComponent("status")
let brewAgent = home.appendingPathComponent("Library/LaunchAgents/sh.brew.threefinger.plist")
func status(_ message: String) {
    try? "\(getpid()) \(message)\n".write(to: statusFile, atomically: true, encoding: .utf8)
}
func err(_ s: String) { FileHandle.standardError.write(Data((s + "\n").utf8)) }
if CommandLine.arguments.contains("--check") {
    print((try? String(contentsOf:statusFile,encoding:.utf8)) ?? "No status", terminator:"")
    exit(0)
}
if CommandLine.arguments.contains("--version") { print("threefinger-local 1.2.0+scroll.1"); exit(0) }
struct Config: Codable { var threshold: Float?; var manipulators: [Manipulator] }
struct Manipulator: Codable { var from: From; var to: [To] }
struct From: Codable { var gesture: String }
struct To: Codable { var key_code: String; var modifiers: [String]? }

let configURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config/threefinger.json")

let config: Config
do {
    config = try JSONDecoder().decode(Config.self, from: Data(contentsOf: configURL))
} catch {
    err("Cannot read \(configURL): \(error)")
    status("invalid config")
    exit(1)
}
let threshold = config.threshold ?? 0.08 // fraction of trackpad width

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

var actions: [String: [(key: CGKeyCode, flags: CGEventFlags)]] = [:]
for m in config.manipulators {
    guard GESTURES.contains(m.from.gesture) else { err("threefinger: unknown gesture '\(m.from.gesture)' — skipping manipulator"); continue }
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
    if let b = bad { err("threefinger: unknown \(b) in '\(m.from.gesture)' — skipping manipulator"); continue }
    actions[m.from.gesture] = seq
}

guard !actions.isEmpty, threshold > 0 else { status("invalid shortcuts"); exit(1) }
if CommandLine.arguments.contains("--validate") {
    for key in actions.keys.sorted() { print(key, actions[key]!) }
    exit(0)
}
guard CommandLine.arguments.count == 1, getppid() == 1 else {
    err("Run this copy via launchd, or use --check, --version, --validate.")
    exit(2)
}
let axTrusted = AXIsProcessTrustedWithOptions(
    [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary)
if !axTrusted {
    status("waiting for Accessibility")
    Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
        if AXIsProcessTrusted() { exit(0) }
    }
    CFRunLoopRun()
    exit(1)
}
func fire(_ gesture: String) {
    guard let seq = actions[gesture] else { return } // unmapped gesture: fire nothing
    let src = CGEventSource(stateID: .hidSystemState)
    for (key, flags) in seq {
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: src, virtualKey: key, keyDown: down)
            e?.flags = flags
            e?.post(tap: .cghidEventTap)
        }
    }

}

let lock = NSLock()
var tracks = [UInt:Gesture]()
var tap: CFMachPort?
let frameCallback: MTFrameCallbackFunction = { device, touches, n, _, _ in
    var count = 0, x: Float = 0, y: Float = 0
    if let t = touches {
        for i in 0..<Int(n) where t[i].state == MTTouchState(MTTouchStateTouching) {
            count += 1
            x += t[i].normalizedPosition.position.x
            y += t[i].normalizedPosition.position.y
        }
    }
    let id = UInt(bitPattern: device)
    lock.lock()
    let action = tracks[id,default:Gesture()].touch(count, x:x/3, y:y/3,
        at: ProcessInfo.processInfo.systemUptime, threshold:threshold)
    lock.unlock()
    if let name = action { fire(name) }
}

// Subscribe only to wheel events. No keyboard, pointer, or native swipe events.
let handler: CGEventTapCallBack = { _, kind, event, _ in
    if kind == .tapDisabledByTimeout || kind == .tapDisabledByUserInput {
        if let tap = tap { CGEvent.tapEnable(tap: tap, enable:true) }
        return Unmanaged.passUnretained(event)
    }
    if kind != .scrollWheel || event.getIntegerValueField(.scrollWheelEventIsContinuous) == 0 {
        return Unmanaged.passUnretained(event)
    }
    let now = ProcessInfo.processInfo.systemUptime
    let phase = event.getIntegerValueField(.scrollWheelEventScrollPhase)
    let momentum = event.getIntegerValueField(.scrollWheelEventMomentumPhase)
    lock.lock()
    defer { lock.unlock() }
    // A scroll event does not reliably identify a trackpad. Never suppress
    // when another device is actively doing a two- or four-finger gesture.
    let other = tracks.values.contains {
        ($0.count == 2 && !$0.blocking || $0.count >= 4) && now - $0.lastFrame < 0.25
    }
    if !other {
        for id in Array(tracks.keys) {
            if tracks[id]?.suppress(continuous:true, phase:phase, momentum:momentum, at:now) == true {
                return nil
            }
        }
    }
    return Unmanaged.passUnretained(event)
}

// The private framework's binary is in the dyld shared cache — dlopen by path
// still works, and dlsym avoids linking against it at build time.
guard let lib = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW) else {
    fatalError("dlopen MultitouchSupport failed")
}
func sym<T>(_ name: String, _ type: T.Type) -> T {
    guard let p = dlsym(lib, name) else { fatalError("dlsym \(name) failed") }
    return unsafeBitCast(p, to: T.self)
}
let MTDeviceCreateList = sym("MTDeviceCreateList", (@convention(c) () -> Unmanaged<CFMutableArray>?).self)
let MTRegisterContactFrameCallback = sym("MTRegisterContactFrameCallback", (@convention(c) (MTDeviceRef?, MTFrameCallbackFunction?) -> Void).self)
let MTDeviceStart = sym("MTDeviceStart", (@convention(c) (MTDeviceRef?, Int32) -> Void).self)
let MTDeviceStop = sym("MTDeviceStop", (@convention(c) (MTDeviceRef?) -> Void).self)

// Devices registered before a sleep stop delivering frames after wake — the
// process stays alive and silently does nothing. Re-register on every wake.
var devices = [MTDeviceRef?]()
@Sendable func watchDevices() {
    for dev in devices { MTDeviceStop(dev) }
    devices = []

    lock.lock()
    tracks.removeAll()
    lock.unlock()
    guard let list = MTDeviceCreateList()?.takeUnretainedValue(), CFArrayGetCount(list) > 0 else { return }
    for i in 0..<CFArrayGetCount(list) {
        let dev = UnsafeMutableRawPointer(mutating: CFArrayGetValueAtIndex(list, i))
        MTRegisterContactFrameCallback(dev, frameCallback)
        MTDeviceStart(dev, 0)
        devices.append(dev)
    }

}
guard let port = CGEvent.tapCreate(tap:.cgSessionEventTap, place:.headInsertEventTap,
    options:.defaultTap, eventsOfInterest:1 << CGEventType.scrollWheel.rawValue,
    callback:handler, userInfo:nil) else {
    status("scroll filter unavailable")
    exit(1)
}
tap = port
CGEvent.tapEnable(tap:port,enable:false)
guard let list = MTDeviceCreateList()?.takeUnretainedValue(), CFArrayGetCount(list) > 0 else {
    status("no trackpad detected")
    exit(1)
}
// A standby process only probes permissions. The Homebrew app still handles
// every swipe until the switch script has cleanly stopped it.
if !FileManager.default.fileExists(atPath:base.appendingPathComponent("enabled").path)
    || FileManager.default.fileExists(atPath:brewAgent.path) {
    status("ready (standby)")
    CFRunLoopRun()
    exit(0)
}
let runSource = CFMachPortCreateRunLoopSource(nil, port, 0)
CFRunLoopAddSource(CFRunLoopGetMain(), runSource, .commonModes)
CGEvent.tapEnable(tap:port,enable:true)
func activate() {
    watchDevices()
    if !CGEvent.tapIsEnabled(tap:port) { CGEvent.tapEnable(tap:port, enable:true) }
    guard !devices.isEmpty, CGEvent.tapIsEnabled(tap:port) else {
        status("activation failed")
        exit(1)
    }
    status("active, scroll filter on, \(devices.count) device(s), \(actions.count) gestures")
}
activate()
let wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
    forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
) { _ in activate() }
CFRunLoopRun()
