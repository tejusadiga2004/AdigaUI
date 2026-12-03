#if os(Linux)
/// A heap copy of a libwayland listener struct.
///
/// libwayland keeps the pointer it is given in `*_add_listener` and reads the function pointers from it on every event.
/// A listener declared as a local `var` is therefore read after its stack frame is gone. The owner of the proxy keeps
/// this storage for as long as the proxy can receive events.
/// The storage is never mutated after `init`, so it can move between isolation regions.
final class ListenerStorage<T>: @unchecked Sendable {
    let pointer: UnsafeMutablePointer<T>

    init(_ value: T) {
        pointer = UnsafeMutablePointer<T>.allocate(capacity: 1)
        pointer.initialize(to: value)
    }

    deinit {
        pointer.deinitialize(count: 1)
        pointer.deallocate()
    }
}
#endif
