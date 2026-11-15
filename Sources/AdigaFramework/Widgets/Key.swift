import Synchronization

/// Identity hint for a widget among its siblings (Design §4.2).
///
/// Two widgets of the same type whose keys are equal reconcile to the same element.
/// Create keys with:
/// - `Key.value(_:)` (Flutter's ValueKey): equal when the values are equal.
/// - `Key.unique()` (Flutter's UniqueKey): equal to no other key.
/// - `Key.global()` (Flutter's GlobalKey): unique, and its element can move to another parent within one build
///   scope. Look it up with `BuildOwner.element(for:)`.
public struct Key: Hashable {
    private let id: AnyHashable

    /// `true` for keys from `Key.global()`.
    public let isGlobal: Bool

    private init(id: AnyHashable, isGlobal: Bool = false) {
        self.id = id
        self.isGlobal = isGlobal
    }

    /// A key that can move its element to another parent within one build scope (Flutter's GlobalKey).
    public static func global() -> Key {
        Key(id: AnyHashable(UniqueToken(serial: nextSerial())), isGlobal: true)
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
