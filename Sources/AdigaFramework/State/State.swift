import Foundation

/// Element-owned storage for a value declared on a `ComponentWidget` (Design §4.7, E5-S2).
///
/// ```swift
/// struct Counter: ComponentWidget {
///     @State var count = 0
///     func build(context: any BuildContext) -> any Widget { LeafWidget(tag: count) }
/// }
/// ```
///
/// The value lives in the element, not in the widget struct. The initial value is used only when the
/// element mounts. Later widget updates keep the stored value. Writing marks the owning element dirty,
/// so the next build phase rebuilds it. Writes from closures captured by an earlier build reach the
/// same storage.
///
/// Limits (M1):
/// - Mount the same widget value in one place only. A second mount of the same value shares its storage.
/// - Do not write `@State` during `build(context:)`. The write marks the element that is building.
/// - Not yet: `$value` bindings (`Binding`), `initState`/`dispose` hooks, and `@State` on structs that are
///   not `ComponentWidget`s. Writes after unmount do nothing.
@MainActor
@propertyWrapper
public struct State<Value>: DynamicProperty {
    private let stateBox: StateBox<Value>

    /// Creates the wrapper with the value used on first mount.
    public init(wrappedValue: Value) {
        stateBox = StateBox(wrappedValue)
    }

    /// Creates the wrapper with the value used on first mount. A `Codable` value is also saved and restored when the
    /// app restarts under `adiga watch` (see `StateRestoration`).
    public init(wrappedValue: Value) where Value: Codable {
        stateBox = StateBox(wrappedValue)
        stateBox.enableSnapshots()
    }

    /// `$value` gives a `Binding` that reads and writes this storage.
    public var projectedValue: Binding<Value> {
        let box = stateBox
        return Binding(get: { box.value }, set: { box.value = $0 })
    }

    /// The stored value. Reading it reads the element's storage. Writing it marks the element dirty.
    public var wrappedValue: Value {
        get { stateBox.value }
        nonmutating set { stateBox.value = newValue }
    }

    var dynamicBox: any DynamicBox { stateBox }
}

/// The reference box behind `State` and the element's persistent storage.
@MainActor
internal final class StateBox<Value>: DynamicBox {
    private var stored: Value
    private var forwardedTo: StateBox<Value>?
    /// Set once an element adopts this box. A box that was never adopted is one the framework does not own
    /// (for example `@State` nested in another type), so its writes would be lost silently.
    private var adopted = false

    weak var owner: Element? {
        didSet {
            if owner != nil { adopted = true }
        }
    }

    init(_ value: Value) {
        stored = value
    }

    /// The value in the persistent box. Writes mark its owner dirty.
    var value: Value {
        get { resolved.stored }
        set {
            let target = resolved
            precondition(
                target.adopted,
                "@State was written but no element owns it. Declare @State directly on a ComponentWidget's stored properties; state nested in other types is not persisted."
            )
            target.stored = newValue
            target.owner?.markNeedsBuild()
        }
    }

    private var resolved: StateBox<Value> { forwardedTo ?? self }

    private var snapshots: (encode: (StateBox<Value>) -> Data?, decode: (StateBox<Value>, Data) -> Bool)?

    /// Lets this box be saved and restored. Called by the `Codable` initializer.
    func enableSnapshots() where Value: Codable {
        snapshots = (
            encode: { try? JSONEncoder().encode($0.stored) },
            decode: { box, data in
                guard let value = try? JSONDecoder().decode(Value.self, from: data) else { return false }
                box.stored = value
                return true
            }
        )
    }

    func encodeSnapshot() -> Data? {
        let target = resolved
        return target.snapshots?.encode(target)
    }

    func restoreSnapshot(_ data: Data) -> Bool {
        let target = resolved
        return target.snapshots?.decode(target, data) ?? false
    }

    var root: any DynamicBox { resolved }

    func forward(to persistent: any DynamicBox) {
        guard let target = persistent as? StateBox<Value> else {
            preconditionFailure("@State forwarded to a box that holds a different value type")
        }
        let newRoot = target.resolved
        guard newRoot !== self else { return }
        forwardedTo = newRoot
    }
}
