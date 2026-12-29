import CoreFoundation

// The array owns its device references. Keep it alive until the last device
// has stopped, then drop it before discovering the next set after wake.
@MainActor
final class DeviceSession {
    private let router: GestureRouter
    private let start: (UnsafeMutableRawPointer) -> Void
    private let stop: (UnsafeMutableRawPointer) -> Void
    private var list: CFArray?

    init(
        router: GestureRouter,
        start: @escaping (UnsafeMutableRawPointer) -> Void,
        stop: @escaping (UnsafeMutableRawPointer) -> Void
    ) {
        self.router = router
        self.start = start
        self.stop = stop
    }

    private var devices: [UnsafeMutableRawPointer] {
        guard let list else { return [] }
        return (0..<CFArrayGetCount(list)).compactMap {
            UnsafeMutableRawPointer(mutating: CFArrayGetValueAtIndex(list, $0))
        }
    }

    func stopAll() {
        router.reset(devices: [])
        for device in devices { stop(device) }
        list = nil
    }

    func restart(discover: () -> CFArray) -> Int {
        stopAll()
        list = discover()
        let current = devices
        router.reset(devices: current.map { UInt(bitPattern: $0) })
        for device in current { start(device) }
        return current.count
    }
}
