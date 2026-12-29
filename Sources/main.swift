// Derived from firedev/threefinger v1.2.0 (MIT, see LICENSE).
// Local edition: gate the service until approved, filter continuous scroll only,
// and avoid tab shortcuts on four-finger gestures. No update or networking code.
import Cocoa
let home = FileManager.default.homeDirectoryForCurrentUser
let base = home.appendingPathComponent("Library/Application Support/ThreeFingerTabs")
let statusFile = base.appendingPathComponent("status")
let brewAgent = home.appendingPathComponent("Library/LaunchAgents/sh.brew.threefinger.plist")
func status(_ message: String) {
    try? "\(getpid()) \(message)\n".write(to: statusFile, atomically: true, encoding: .utf8)
}
func err(_ s: String) { FileHandle.standardError.write(Data((s + "\n").utf8)) }
let args = Array(CommandLine.arguments.dropFirst())
if args == ["--check"] {
    print((try? String(contentsOf:statusFile,encoding:.utf8)) ?? "No status", terminator:"")
    exit(0)
}
if args == ["--version"] { print("three-finger-tabs \(buildVersion)"); exit(0) }
let validating = args == ["--validate"] || (args.count == 2 && args[0] == "--validate" && !args[1].hasPrefix("-"))
guard validating || (args.isEmpty && getppid() == 1) else {
    err("Run via launchd, or use --check, --version, --validate [file].")
    exit(2)
}
let configURL = args.count == 2 ? URL(fileURLWithPath: args[1])
    : home.appendingPathComponent(".config/threefinger.json")
let actions: Actions
let threshold: Float
do {
    (actions, threshold) = try loadConfiguration(configURL)
} catch {
    err("Cannot load \(configURL.path): \(error)")
    if !validating { status("invalid config") }
    exit(1)
}
if validating {
    for gesture in GESTURES {
        guard let sequence = actions[gesture] else { continue }
        let direction = gesture.replacingOccurrences(of: "three_finger_swipe_", with: "")
        print(direction, sequence.map { $0.display }.joined(separator: " → "), separator: "  ")
    }
    print(String(format: "Threshold %g%%", threshold * 100))
    exit(0)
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
    for shortcut in seq {
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: src, virtualKey: shortcut.key, keyDown: down)
            e?.flags = shortcut.flags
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
    let divisor = Float(max(count, 1))
    let action = tracks[id,default:Gesture()].touch(count, x:x/divisor, y:y/divisor,
        at: ProcessInfo.processInfo.systemUptime, threshold:threshold)
    lock.unlock()
    if let name = action { fire(name) }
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
