/// A read-write reference to a value owned elsewhere (SwiftUI's Binding, M1 subset).
///
/// `$count` on an `@State` value gives a `Binding` to it. Declare `@Binding var value: Int` on a child widget to
/// read and write the parent's value through `wrappedValue`. `Binding.constant(_:)` makes one that ignores writes.
@MainActor
@propertyWrapper
public struct Binding<Value> {
    private let read: @MainActor () -> Value
    private let write: @MainActor (Value) -> Void

    /// Creates a binding from a getter and a setter.
    public init(get: @escaping @MainActor () -> Value, set: @escaping @MainActor (Value) -> Void) {
        read = get
        write = set
    }

    /// The bound value. Reading calls the getter, and writing calls the setter.
    public var wrappedValue: Value {
        get { read() }
        nonmutating set { write(newValue) }
    }

    /// The binding itself, so `$value` passes the binding on.
    public var projectedValue: Binding<Value> {
        self
    }

    /// A binding that always returns `value` and ignores writes.
    public static func constant(_ value: Value) -> Binding<Value> {
        Binding(get: { value }, set: { _ in })
    }
}
