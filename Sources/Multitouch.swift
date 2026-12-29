import Foundation

// Keep the framework loaded for the life of the process. Its binary lives in
// the dyld shared cache and is not linked into the executable at build time.
@MainActor
struct Multitouch {
    private typealias CreateList = @convention(c) () -> Unmanaged<CFArray>?
    private typealias Callback = @convention(c) (MTDeviceRef, MTFrameCallbackFunction) -> Void
    private typealias Start = @convention(c) (MTDeviceRef, Int32) -> Void
    private typealias Stop = @convention(c) (MTDeviceRef) -> Void

    private let createList: CreateList
    let session: DeviceSession

    init(router: GestureRouter, callback: @escaping MTFrameCallbackFunction) {
        let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
        guard let library = dlopen(path, RTLD_NOW) else {
            startupFailure("This macOS installation cannot load MultitouchSupport.")
        }
        func symbol<T>(_ name: String, as type: T.Type) -> T {
            guard let pointer = dlsym(library, name) else {
                startupFailure("MultitouchSupport is missing \(name). Check macOS compatibility.")
            }
            return unsafeBitCast(pointer, to: type)
        }

        createList = symbol("MTDeviceCreateList", as: CreateList.self)
        let register = symbol("MTRegisterContactFrameCallback", as: Callback.self)
        let unregister = dlsym(library, "MTUnregisterContactFrameCallback").map {
            unsafeBitCast($0, to: Callback.self)
        }
        let start = symbol("MTDeviceStart", as: Start.self)
        let stop = symbol("MTDeviceStop", as: Stop.self)
        session = DeviceSession(
            router: router,
            start: { device in
                register(device, callback)
                start(device, 0)
            },
            stop: { device in
                unregister?(device, callback)
                stop(device)
            }
        )
    }

    func deviceList() -> CFArray {
        let maxAttempts = 4
        let retryInterval: TimeInterval = 1
        for attempt in 1...maxAttempts {
            // Follow the CF Create rule even for empty retry results.
            if let list = createList()?.takeRetainedValue(), CFArrayGetCount(list) > 0 {
                return list
            }
            if attempt < maxAttempts {
                status("waiting for a trackpad")
                Thread.sleep(forTimeInterval: retryInterval)
            }
        }
        startupFailure("No trackpad detected. Check the connection and Input Monitoring, then restart.")
    }
}
