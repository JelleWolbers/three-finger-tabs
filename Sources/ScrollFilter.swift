import Cocoa

// Subscribe only to wheel events. No keyboard, pointer, or native swipe events.
let handler: CGEventTapCallBack = { _, kind, event, _ in
    if kind == .tapDisabledByTimeout || kind == .tapDisabledByUserInput {
        if let tap = tap { CGEvent.tapEnable(tap: tap, enable: true) }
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
    lock.lock()
    defer { lock.unlock() }
    // A scroll event does not reliably identify a trackpad. Never suppress
    // when another device is actively doing a two- or four-finger gesture.
    let other = tracks.values.contains { $0.prefersNativeScroll(at: now) }
    if !other {
        for id in Array(tracks.keys) {
            if tracks[id]?.suppress(continuous: true, began: began, momentum: momentum, at: now) == true {
                return nil
            }
        }
    }
    return Unmanaged.passUnretained(event)
}
