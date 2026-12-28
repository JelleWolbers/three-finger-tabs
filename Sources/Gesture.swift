// Local changes to threefinger 1.2.0. All state belongs to one trackpad.
// Times are monotonic seconds. A nonzero scroll phase comes from a scroll sequence.
struct Gesture {
    var count = 0
    var lastFrame = -100.0
    var four = false
    var firstThree: Double?
    var origin: (Float, Float)?
    var pending: String?
    var fired = false
    var tailUntil = -100.0
    var momentumUntil = -100.0
    var lastThree = -100.0
    var lastThreeEnd = -100.0
    var blocking = false

    mutating func touch(_ fingers: Int, x: Float, y: Float, at now: Double,
                        threshold: Float) -> String? {
        // Fail open if a device went away without a final release.
        if count > 0 && now - lastFrame > 0.75 { self = Gesture() }
        let was = count
        count = fingers
        lastFrame = now
        if fingers >= 4 {
            four = true
            pending = nil
            blocking = false
            tailUntil = -100
            momentumUntil = -100
        }
        if four {
            if fingers == 0 { self = Gesture() }
            return nil
        }
        if fingers == 3 {
            lastThree = now
            blocking = true
            if firstThree == nil { firstThree = now }
            if let (ox, oy) = origin, !fired && pending == nil {
                let dx = x - ox, dy = y - oy
                // Keep upstream's threshold and horizontal precedence.
                if abs(dx) > threshold { pending = dx < 0 ? "left" : "right" }
                else if abs(dy) > threshold { pending = dy < 0 ? "down" : "up" }
            } else if origin == nil { origin = (x, y) }
        } else {
            origin = nil
            if was == 3 {
                lastThreeEnd = now
                tailUntil = now + 0.065
                momentumUntil = now + 0.20
            }
            // A new two-finger contact should immediately regain normal scrolling,
            // even if the previous three-finger swipe just ended.
            if fingers == 2 && (was < 2 || now - lastThreeEnd > 0.065) {
                blocking = false
                tailUntil = -100
                momentumUntil = -100
            }
        }
        var result: String?
        // Give a fourth finger a short landing window. Resolve very quick flicks at lift.
        if let action = pending, !fired, let start = firstThree,
           fingers == 0 || now - start >= 0.045 {
            fired = true
            pending = nil
            result = "three_finger_swipe_" + action
        }
        if fingers == 0 {
            fired = false
            firstThree = nil
            pending = nil
            blocking = false
        }
        return result
    }

    mutating func suppress(continuous: Bool, phase: Int64, momentum: Int64, at now: Double) -> Bool {
        guard continuous, !four else { return false }
        let liveThree = count == 3 && now - lastThree < 0.25
        if liveThree { return true }
        if momentum != 0 {
            guard now <= momentumUntil else { return false }
            momentumUntil = momentum == 3 ? -100 : now + 0.20
            return true
        }
        if count < 3 && phase & 1 != 0 && !blocking {
            tailUntil = -100
            momentumUntil = -100
        }
        return now <= tailUntil
    }
}
