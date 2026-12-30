@main struct Tests {
    @MainActor static func main() {
        var g = Gesture()
        var checks = 0
        func check(_ condition: Bool, line: Int = #line) {
            precondition(condition, "failure at line \(line)")
            checks += 1
        }
        @discardableResult
        func touch(_ n: Int, _ t: Double, _ x: Float = 0, _ y: Float = 0) -> Direction? {
            g.touch(n, x: x, y: y, at: t, threshold: 0.08)
        }
        func block(_ t: Double, began: Bool = false, momentum: Momentum = .none) -> Bool {
            g.suppress(continuous: true, began: began, momentum: momentum, at: t)
        }
        let finder = "com.apple.finder"
        check(DesktopFocus.matches(bundleID: finder) { "AXScrollArea" })
        check(DesktopFocus.matches(bundleID: finder) { nil })
        check(!DesktopFocus.matches(bundleID: finder) { "AXWindow" })
        enum LookupFailure: Error { case timeout }
        check(!DesktopFocus.matches(bundleID: finder) { throw LookupFailure.timeout })
        check(!DesktopFocus.matches(bundleID: "com.microsoft.VSCode") { fatalError() })

        let swipes: [(Float, Float, Direction)] = [
            (-1, 0, .left), (1, 0, .right), (0, 1, .up), (0, -1, .down),
        ]
        for (x, y, direction) in swipes {
            g = Gesture()
            check(touch(3, 0) == nil)
            check(block(0.001, began: true))
            check(!g.suppress(continuous: false, began: false, momentum: .none, at: 0.01))
            check(touch(3, 0.06, x, y) == direction)
            check(touch(3, 0.07, 0.5, 0.5) == nil)
            check(block(0.075))
            check(touch(2, 0.08) == nil && block(0.085))
            check(touch(0, 0.09) == nil && block(0.095))
            check(
                block(0.1, momentum: .active) && block(0.18, momentum: .active)
                    && block(0.22, momentum: .ended))
            check(!block(0.23, momentum: .active))
        }
        g = Gesture()
        for i in 0...100 {
            let time = Double(i) / 100
            check(touch(2, time, Float(time), 0) == nil && !block(time))
        }
        touch(0, 1.01)
        check(!block(1.02, momentum: .active))
        touch(3, 1.1)
        touch(3, 1.115, 0, 0.15)
        check(touch(0, 1.13) == .up)
        touch(1, 1.14)
        touch(2, 1.145)
        check(!block(1.15, began: true) && !block(1.16) && !block(1.17, momentum: .active))
        for start in [2, 3, 4] {
            g = Gesture()
            check(touch(start, 0) == nil && touch(3, 0.01, 0.15, 0) == nil)
            check(touch(4, 0.02) == nil && !block(0.03))
            check(touch(3, 0.12) == nil && touch(3, 0.22, 1, 1) == nil && !block(0.23))
            check(touch(0, 0.25) == nil)
            touch(3, 0.3)
            check(touch(3, 0.4, 0, 1) == .up)
        }
        g = Gesture()
        touch(3, 0)
        touch(2, 0.05)
        touch(2, 0.15)
        check(!block(0.16))
        touch(0, 0.18)
        touch(3, 0.2)
        check(!block(1.0))
        check(touch(2, 1.1) == nil && !block(1.11))
        // A pending close must never fire after a partial lift, even on a later release.
        for remaining in [1, 2] {
            g = Gesture()
            touch(3, 0, 0.5, 0.5)
            check(touch(3, 0.015, 0.5, 0.38) == nil)
            check(touch(remaining, 0.020) == nil)
            check(touch(remaining, 0.050) == nil)
            check(touch(0, 0.125) == nil)
        }

        // A fresh third contact starts its own fourth-finger window.
        g = Gesture()
        touch(3, 0)
        touch(2, 0.010)
        touch(2, 0.110)
        touch(3, 0.150, 0.5, 0.5)
        check(touch(3, 0.163, 0.5, 0.38) == nil)
        check(touch(4, 0.170) == nil)
        check(touch(0, 0.200) == nil)

        // A cancelled pending action must not survive into the next direction.
        g = Gesture()
        touch(3, 0, 0.5, 0.5)
        touch(3, 0.015, 0.5, 0.38)
        check(touch(2, 0.020) == nil && !block(0.021, began: true))
        touch(3, 0.040, 0.5, 0.5)
        check(touch(3, 0.084, 0.5, 0.60) == nil)
        check(touch(3, 0.086, 0.5, 0.60) == .up)
        touch(2, 0.090)
        touch(3, 0.100)
        check(touch(3, 0.180, 0, 0.2) == nil)
        check(touch(0, 0.200) == nil)

        // A third finger brushing an established two-finger scroll must not
        // take it over, even if it stays down past the fourth-finger window.
        for sign: Float in [-1, 1] {
            g = Gesture()
            touch(2, 0, 0.5, 0.5)
            touch(2, 0.080, 0.5, 0.5 + sign * 0.14)
            check(touch(3, 0.100, 0.5, 0.5) == nil && !block(0.101))
            check(touch(3, 0.132, 0.5, 0.5 + sign * 0.09) == nil)
            check(touch(3, 0.150, 0.5, 0.5 + sign * 0.12) == nil && !block(0.151))
            check(touch(2, 0.160) == nil && !block(0.161))
            check(touch(0, 0.180) == nil && !block(0.190, momentum: .active))
            touch(3, 0.200)
            check(touch(3, 0.215, 0, 0.08) == nil)
            check(touch(3, 0.225, 0, 0.081) == nil)
            check(touch(0, 0.230) == .up)
        }
        // A short two-finger landing before a swipe is still allowed.
        g = Gesture()
        touch(2, 0)
        touch(2, 0.008, 0, 0.02)
        check(g.prefersNativeScroll(at: 0.009))
        touch(3, 0.010)
        check(!g.prefersNativeScroll(at: 0.011))
        check(touch(3, 0.080, 0, 0.08) == nil)
        check(touch(3, 0.090, 0, 0.09) == .up)

        // Two fingers on an interrupted flick immediately regain scrolling.
        g = Gesture()
        touch(3, 0)
        touch(3, 0.015, 0, 0.2)
        check(touch(2, 0.020) == nil && g.prefersNativeScroll(at: 0.021))
        check(touch(0, 0.024) == nil)
        check(!block(0.030, momentum: .active))
        // Keep the first direction and fire exactly at the landing deadline.
        g = Gesture()
        touch(3, 0)
        check(touch(3, 0.044, -0.09, -0.24) == nil)
        check(touch(3, 0.045, 0, -0.24) == .left)

        // The release and renewable momentum deadlines are inclusive.
        touch(0, 0.05)
        let release = 0.05 + 0.065
        check(block(release) && !block(release.nextUp))
        let deadline = 0.05 + 0.2
        check(block(deadline, momentum: .active))
        let renewed = deadline + 0.2
        check(block(renewed, momentum: .active))
        check(!block((renewed + 0.2).nextUp, momentum: .active))

        g = Gesture()
        touch(3, 0)
        check(block(0.25.nextDown) && !block(0.25))
        check(touch(3, 0.75.nextUp, 0, -1) == nil)
        touch(0, 0.80)
        check(!block(0.81, began: true))
        check(!block(0.82, momentum: .active))
        print("Passed \(checks) simulated checks")
        testDevices()
    }
}
