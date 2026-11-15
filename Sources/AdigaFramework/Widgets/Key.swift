import Synchronization

/// Identity hint for a widget among its siblings (Design §4.2).
///
/// Two widgets of the same type whose keys are equal reconcile to the same element.
/// Create keys with `Key.value(_:)` or `Key.unique()`.
///
/// Not yet: `GlobalKey` and the inactive-element registry (E4-S1-T2, E4-S2-T5).
public struct Key: Hashable {
    private let id: AnyHashable

    private init(id: AnyHashable) {
        self.id = id
    }

    /// A key equal to any other key made from an equal value of the same type.
    public static func value<T: Hashable>(_ value: T) -> Key {
        Key(id: AnyHashable(value))
    }

    /// A key that is not equal to any other key.
    public static func unique() -> Key {
        Key(id: AnyHashable(UniqueToken(serial: nextSerial())))
    }

    private struct UniqueToken: Hashable {
        let serial: UInt64
    }

    // Process-wide counter for `unique()`. Guarded by a Mutex, so it is safe under strict concurrency.
    private static let serialCounter = Mutex<UInt64>(0)

    private static func nextSerial() -> UInt64 {
        serialCounter.withLock { state in
            state += 1
            return state
        }
    }
}
