/// A key for one environment value (SwiftUI's EnvironmentKey). Declare one per value, then add a computed property
/// on `EnvironmentValues` that reads and writes it.
public protocol EnvironmentKey {
    /// The type of the value. Must be `Hashable`, so scopes can tell when it changed.
    associatedtype Value: Hashable & Sendable

    /// The value when no scope above sets it.
    static var defaultValue: Value { get }
}

/// Values a subtree inherits from its nearest `EnvironmentScope` (SwiftUI's EnvironmentValues, M1 subset).
public struct EnvironmentValues: Hashable {
    private var storage: [ObjectIdentifier: AnyHashable] = [:]

    /// Creates an empty set: every key reads its default value.
    public init() {}

    /// Reads or writes the value for `key`. Reading an unset key returns its default.
    public subscript<Key: EnvironmentKey>(_ key: Key.Type) -> Key.Value {
        get { storage[ObjectIdentifier(key)]?.base as? Key.Value ?? Key.defaultValue }
        set { storage[ObjectIdentifier(key)] = AnyHashable(newValue) }
    }
}

/// Makes `values` available to its subtree (Flutter's InheritedWidget for environment data). The scope replaces the whole
/// value set for its subtree: a nested scope does not inherit the keys that it does not set. Set every key the subtree
/// needs in the nested scope, or pass the outer values through.
/// Descendants read a value with `@Environment(\.keyPath)`. A changed set rebuilds them.
public struct EnvironmentScope: InheritedWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The values for the subtree.
    public var values: EnvironmentValues
    /// The subtree.
    public var child: (any Widget)?

    /// Creates a scope with `values` over `child`.
    public init(key: Key? = nil, values: EnvironmentValues, child: (any Widget)? = nil) {
        self.key = key
        self.values = values
        self.child = child
    }

    /// Dependents rebuild when the values differ.
    public func updateShouldNotify(_ oldWidget: any InheritedWidget) -> Bool {
        (oldWidget as? EnvironmentScope)?.values != values
    }
}

/// Reads one environment value from the nearest `EnvironmentScope` above the widget that declares it (SwiftUI's
/// @Environment, M1 subset). The read registers the widget as a dependent, so a change rebuilds it.
///
/// ```swift
/// struct Badge: ComponentWidget {
///     @Environment(\.accent) var accent
///     func build(context: any BuildContext) -> any Widget { ColoredBox(color: accent) }
/// }
/// ```
@MainActor
@propertyWrapper
public struct Environment<Value>: DynamicProperty {
    private let box: EnvironmentBox<Value>

    /// Creates a wrapper that reads `keyPath` from `EnvironmentValues`.
    public init(_ keyPath: KeyPath<EnvironmentValues, Value>) {
        box = EnvironmentBox(keyPath)
    }

    /// The value from the nearest scope, or the key's default. Reading during build records a dependency.
    /// Outside a mounted element there is no scope to read, so this returns the key's default and records nothing.
    public var wrappedValue: Value {
        box.currentValue()
    }

    var dynamicBox: any DynamicBox { box }
}

/// Storage for one `@Environment` property. Its owner is the element of the widget that declares it.
@MainActor
internal final class EnvironmentBox<Value>: DynamicBox {
    let keyPath: KeyPath<EnvironmentValues, Value>
    weak var owner: Element?
    private var forwardedTo: EnvironmentBox<Value>?

    init(_ keyPath: KeyPath<EnvironmentValues, Value>) {
        self.keyPath = keyPath
    }

    var root: any DynamicBox { resolved }

    private var resolved: EnvironmentBox<Value> { forwardedTo ?? self }

    func forward(to persistent: any DynamicBox) {
        guard let target = persistent as? EnvironmentBox<Value> else {
            preconditionFailure("@Environment forwarded to a box for a different value type")
        }
        let newRoot = target.resolved
        guard newRoot !== self else { return }
        forwardedTo = newRoot
    }

    /// Reads the value through the persistent owner. Without an owner or a scope, the key's default applies.
    func currentValue() -> Value {
        let box = resolved
        let values = box.owner?.dependOnInheritedWidget(of: EnvironmentScope.self)?.values ?? EnvironmentValues()
        return values[keyPath: box.keyPath]
    }
}
