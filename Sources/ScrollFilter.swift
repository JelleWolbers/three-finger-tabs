import Cocoa

// Subscribe only to wheel events. No keyboard, pointer, or native swipe events.
private let scrollHandler: CGEventTapCallBack = { _, kind, event, _ in
    if kind == .tapDisabledByTimeout || kind == .tapDisabledByUserInput {
        // The tap source is installed exclusively on the main run loop.
        MainActor.assumeIsolated { CGEvent.tapEnable(tap: port, enable: true) }
        return Unmanaged.passUnretained(event)
    }
    if kind != .scrollWheel || event.getIntegerValueField(.scrollWheelEventIsContinuous) == 0 {
        return Unmanaged.passUnretained(event)
    }
    let now = ProcessInfo.processInfo.systemUptime
    let phase = event.getIntegerValueField(.scrollWheelEventScrollPhase)
    let began = phase & Int64(CGScrollPhase.began.rawValue) != 0
    let momentum: Momentum
    switch event.getIntegerValueField(.scrollWheelEventMomentumPhase) {
    case Int64(CGMomentumScrollPhase.none.rawValue): momentum = .none
    case Int64(CGMomentumScrollPhase.end.rawValue): momentum = .ended
    default: momentum = .active
    }
    if router.suppress(began: began, momentum: momentum, at: now) { return nil }
    return Unmanaged.passUnretained(event)
}

@MainActor func makeScrollTap() -> CFMachPort {
    guard
        let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap,
            options: .defaultTap, eventsOfInterest: 1 << CGEventType.scrollWheel.rawValue,
            callback: scrollHandler, userInfo: nil)
    else {
        startupFailure("Cannot create the scroll filter. Check Accessibility, then restart.")
    }
    CGEvent.tapEnable(tap: port, enable: false)
    return port
}
