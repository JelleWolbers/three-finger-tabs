@main struct Tests {
    static func main() {
        var g = Gesture()
        var checks = 0
        func check(_ condition: Bool, line: Int = #line) {
            precondition(condition, "failure at line \(line)")
            checks += 1
        }
        @discardableResult
        func touch(_ n: Int, _ t: Double, _ x: Float = 0, _ y: Float = 0) -> String? {
            g.touch(n, x:x, y:y, at:t, threshold:0.08)
        }
        func block(_ t: Double, _ phase: Int64 = 2, _ momentum: Int64 = 0) -> Bool {
            g.suppress(continuous:true, phase:phase, momentum:momentum, at:t)
        }
        for (x,y,dir) in [(-1,0,"left"),(1,0,"right"),(0,1,"up"),(0,-1,"down")] {
            g = Gesture()
            check(touch(3,0) == nil)
            check(block(0.001,1))
            check(!g.suppress(continuous:false,phase:0,momentum:0,at:0.01))
            check(touch(3,0.06,Float(x),Float(y)) == "three_finger_swipe_" + dir)
            check(touch(3,0.07,0.5,0.5) == nil)
            check(block(0.075,0))
            check(touch(2,0.08) == nil && block(0.085))
            check(touch(0,0.09) == nil && block(0.095,4))
            check(block(0.1,0,1) && block(0.18,0,2) && block(0.22,0,3))
            check(!block(0.23,0,1))
        }
        g = Gesture()
        for i in 0...100 {
            let time = Double(i)/100
            check(touch(2,time,Float(time),0) == nil && !block(time))
        }
        touch(0,1.01)
        check(!block(1.02,0,1))
        touch(3,1.1); touch(3,1.115,0,0.15)
        check(touch(0,1.13) == "three_finger_swipe_up")
        touch(1,1.14); touch(2,1.145)
        check(!block(1.15,1) && !block(1.16) && !block(1.17,0,1))
        for start in [2,3,4] {
            g = Gesture()
            check(touch(start,0) == nil && touch(3,0.01,0.15,0) == nil)
            check(touch(4,0.02) == nil && !block(0.03))
            check(touch(3,0.12) == nil && touch(3,0.22,1,1) == nil && !block(0.23))
            check(touch(0,0.25) == nil)
            touch(3,0.3)
            check(touch(3,0.4,0,1) == "three_finger_swipe_up")
        }
        g = Gesture()
        touch(3,0); touch(2,0.05); touch(2,0.15)
        check(!block(0.16))
        touch(0,0.18); touch(3,0.2)
        check(!block(1.0))
        check(touch(2,1.1) == nil && !block(1.11))
        print("Passed \(checks) simulated checks")
    }
}
