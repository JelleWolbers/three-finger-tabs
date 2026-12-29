// One recognizer per trackpad. Times are monotonic seconds, positions normalized.
struct Gesture {
    private enum State {
        case idle
        case two(x: Float, y: Float)
        case tracking(start: Double, x: Float, y: Float, pending: String?)
        case fired
        case nativeUntilLift
    }

    private static let landingWindow = 0.045
    private static let releaseWindow = 0.065
    private static let momentumWindow = 0.20
    private static let frameLifetime = 0.25
    private static let staleContact = 0.75

    private var state = State.idle
    private var count = 0
    private var lastFrame = 0.0
    private var tailUntil = -Double.infinity
    private var momentumUntil = -Double.infinity

    private mutating func clearSuppression() {
        tailUntil = -.infinity
        momentumUntil = -.infinity
    }

    func prefersNativeScroll(at now: Double) -> Bool {
        guard now - lastFrame < Self.frameLifetime else { return false }
        if case .nativeUntilLift = state { return true }
        return count == 2 && now > tailUntil
    }

    mutating func touch(_ fingers: Int, x: Float, y: Float, at now: Double,
                        threshold: Float) -> String? {
        if count > 0 && now - lastFrame > Self.staleContact { self = Gesture() }
        let previous = count
        count = fingers
        lastFrame = now

        if fingers >= 4 { state = .nativeUntilLift }
        if case .nativeUntilLift = state {
            clearSuppression()
            if fingers == 0 { state = .idle }
            return nil
        }

        if previous == 3 && fingers < 3 {
            tailUntil = now + Self.releaseWindow
            momentumUntil = now + Self.momentumWindow
        }

        if fingers == 0 {
            defer { state = .idle }
            // Only a direct full lift completes an early flick.
            if case let .tracking(_, _, _, pending?) = state { return pending }
            return nil
        }
        if case .fired = state {
            if fingers == 2 && (previous < 2 || now > tailUntil) { clearSuppression() }
            return nil
        }

        if fingers == 2 {
            clearSuppression()
            // Once two fingers have travelled the swipe threshold, a third
            // contact belongs to that scroll until the hand lifts.
            if case let .two(ox, oy) = state {
                if abs(x - ox) > threshold || abs(y - oy) > threshold {
                    state = .nativeUntilLift
                }
            } else {
                state = .two(x: x, y: y)
            }
            return nil
        }
        guard fingers == 3 else {
            state = .idle
            return nil
        }

        guard case let .tracking(start, ox, oy, pending) = state else {
            state = .tracking(start: now, x: x, y: y, pending: nil)
            return nil
        }
        let dx = x - ox, dy = y - oy
        let action: String
        if let pending = pending {
            action = pending
        } else if abs(dx) > threshold {
            action = dx < 0 ? "three_finger_swipe_left" : "three_finger_swipe_right"
        } else if abs(dy) > threshold {
            action = dy < 0 ? "three_finger_swipe_down" : "three_finger_swipe_up"
        } else {
            return nil
        }
        guard now - start >= Self.landingWindow else {
            state = .tracking(start: start, x: ox, y: oy, pending: action)
            return nil
        }
        state = .fired
        return action
    }

    mutating func suppress(continuous: Bool, phase: Int64, momentum: Int64, at now: Double) -> Bool {
        guard continuous else { return false }
        if case .nativeUntilLift = state { return false }
        if count == 3 && now - lastFrame < Self.frameLifetime { return true }
        if momentum != 0 {
            guard now <= momentumUntil else { return false }
            momentumUntil = momentum == 3 ? -.infinity : now + Self.momentumWindow
            return true
        }
        if count == 0 && phase & 1 != 0 { clearSuppression() }
        return now <= tailUntil
    }
}
