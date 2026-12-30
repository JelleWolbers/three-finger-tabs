// Derived from firedev/threefinger v1.2.0 (MIT, see LICENSE).
import Cocoa

let home = FileManager.default.homeDirectoryForCurrentUser
let base = home.appendingPathComponent("Library/Application Support/ThreeFingerTabs")
let statusFile = base.appendingPathComponent("status")
let brewAgent = home.appendingPathComponent("Library/LaunchAgents/sh.brew.threefinger.plist")

@Sendable func status(_ message: String) {
    try? "\(getpid()) \(message)\n".write(to: statusFile, atomically: true, encoding: .utf8)
}

@Sendable func err(_ message: String) {
    FileHandle.standardError.write(Data((message + "\n").utf8))
}

// The LaunchAgent leaves handled failures stopped until kickstart or login.
@Sendable func startupFailure(_ message: String) -> Never {
    status("startup failed — \(message)")
    err(message)
    exit(1)
}

let args = Array(CommandLine.arguments.dropFirst())
if args == ["--check"] {
    guard let record = try? String(contentsOf: statusFile, encoding: .utf8),
        let token = record.split(separator: " ").first,
        let pid = Int32(token), pid > 0
    else {
        err("No service status found.")
        exit(1)
    }
    print(record, terminator: "")
    guard record.hasPrefix("\(pid) active, scroll filter on,") else { exit(1) }
    guard kill(pid, 0) == 0 else {
        err(
            errno == ESRCH
                ? "The recorded process is no longer running." : "Cannot verify the recorded process.")
        exit(1)
    }
    exit(0)
}
if args == ["--version"] {
    print("three-finger-tabs \(buildVersion)")
    exit(0)
}
let validating =
    args == ["--validate"] || (args.count == 2 && args[0] == "--validate" && !args[1].hasPrefix("-"))
guard validating || (args.isEmpty && getppid() == 1) else {
    err("Run via launchd, or use --check, --version, --validate [file].")
    exit(2)
}
let configURL =
    args.count == 2
    ? URL(fileURLWithPath: args[1])
    : home.appendingPathComponent(".config/three-finger-tabs-config.json")
let actions: Actions
let threshold: Float
do {
    (actions, threshold) = try loadConfiguration(configURL)
} catch {
    let message = "Cannot load \(configURL.path): \(error)"
    if !validating { startupFailure(message) }
    err(message)
    exit(1)
}
if validating {
    for gesture in Direction.allCases {
        guard let sequence = actions[gesture] else { continue }
        print(gesture.rawValue, sequence.map { $0.display }.joined(separator: " → "), separator: "  ")
    }
    print(String(format: "Threshold %g%%", threshold * 100))
    exit(0)
}

let axTrusted = AXIsProcessTrustedWithOptions(
    [TFTAccessibilityPromptKey(): true] as CFDictionary)
if !axTrusted {
    status("waiting for Accessibility")
    let permissionPollInterval: TimeInterval = 2
    Timer.scheduledTimer(withTimeInterval: permissionPollInterval, repeats: true) { _ in
        if AXIsProcessTrusted() { exit(0) }
    }
    CFRunLoopRun()
    exit(1)
}

func fire(_ gesture: Direction) {
    guard let sequence = actions[gesture], !DesktopFocus.isActive() else { return }
    let source = CGEventSource(stateID: .hidSystemState)
    for shortcut in sequence {
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: shortcut.key, keyDown: down)
            event?.flags = shortcut.flags
            event?.post(tap: .cghidEventTap)
        }
    }
}

let router = GestureRouter()

// Called by MultitouchSupport on its own thread. Read the contact buffer
// synchronously and never retain its pointers beyond the callback.
func frameCallback(
    _ device: MTDeviceRef?, _ touches: UnsafeMutablePointer<MTTouch>?,
    _ touchCount: Int32, _: Double, _: Int32
) {
    var count = 0
    var x: Float = 0
    var y: Float = 0
    if let touches, touchCount > 0 {
        for i in 0..<Int(touchCount) where touches[i].state == MTTouchState(MTTouchStateTouching) {
            count += 1
            x += touches[i].normalizedPosition.position.x
            y += touches[i].normalizedPosition.position.y
        }
    }
    let divisor = Float(max(count, 1))
    let direction = router.touch(
        device: UInt(bitPattern: device), fingers: count, x: x / divisor, y: y / divisor,
        at: ProcessInfo.processInfo.systemUptime, threshold: threshold
    )
    if let direction { fire(direction) }
}

let multitouch = Multitouch(router: router, callback: frameCallback)
let port = makeScrollTap()

// A standby process only probes permissions. The Homebrew app still handles
// every swipe until the switch script has cleanly stopped it.
if !FileManager.default.fileExists(atPath: base.appendingPathComponent("enabled").path)
    || FileManager.default.fileExists(atPath: brewAgent.path)
{
    _ = multitouch.deviceList()
    status("ready (standby)")
    CFRunLoopRun()
    exit(0)
}

let runSource = CFMachPortCreateRunLoopSource(nil, port, 0)
CFRunLoopAddSource(CFRunLoopGetMain(), runSource, .commonModes)

let activate: @MainActor @Sendable () -> Void = {
    // Let native scrolling through while the trackpad comes back online.
    CGEvent.tapEnable(tap: port, enable: false)
    let count = multitouch.session.restart(discover: multitouch.deviceList)
    if !CGEvent.tapIsEnabled(tap: port) { CGEvent.tapEnable(tap: port, enable: true) }
    guard count > 0, CGEvent.tapIsEnabled(tap: port) else {
        startupFailure("Cannot enable the scroll filter. Check Accessibility, then restart.")
    }
    status("active, scroll filter on, \(count) device(s), \(actions.count) gestures")
}
activate()
let wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
    forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
) { _ in
    MainActor.assumeIsolated { activate() }
}
CFRunLoopRun()
NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
multitouch.session.stopAll()
