/// A minimal observable: listeners are called on the main actor when `notifyListeners()` runs.
/// Mirrors Flutter's `ChangeNotifier`.
@MainActor
open class ChangeNotifier {
    public struct ListenerID: Hashable, Sendable {
        let raw: Int
    }

    private var nextID = 0
    private var listeners: [(id: ListenerID, callback: @MainActor () -> Void)] = []

    public init() {}

    public var hasListeners: Bool { !listeners.isEmpty }

    @discardableResult
    public func addListener(_ listener: @escaping @MainActor () -> Void) -> ListenerID {
        let id = ListenerID(raw: nextID)
        nextID += 1
        listeners.append((id: id, callback: listener))
        return id
    }

    public func removeListener(_ id: ListenerID) {
        listeners.removeAll { $0.id == id }
    }

    public func notifyListeners() {
        // Iterate over a snapshot so listeners may add or remove listeners while being notified.
        let snapshot = listeners
        for entry in snapshot {
            entry.callback()
        }
    }

    public func dispose() {
        listeners.removeAll()
    }
}

/// A `ChangeNotifier` that holds a value and notifies when it changes (by `==`).
@MainActor
public final class ValueNotifier<Value: Equatable>: ChangeNotifier {
    public var value: Value {
        didSet {
            if value != oldValue {
                notifyListeners()
            }
        }
    }

    public init(_ value: Value) {
        self.value = value
        super.init()
    }
}
