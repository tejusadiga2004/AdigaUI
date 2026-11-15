import AdigaFoundation

/// A model object whose `@Observed` properties notify observers when they change (Design §4.6, §4.7).
@MainActor
public protocol ObservableModel: AnyObject {
    /// The notifier that every `@Observed` write triggers.
    var changeNotifier: ChangeNotifier { get }
}

/// A model property whose writes notify the model's `changeNotifier` (Design §4.7, E5-S3).
///
/// Declare it on an `ObservableModel` class: `@Observed var count = 0`. Design §4.7 names `@Observed`
/// as a macro. This milestone implements it as a property wrapper instead, which needs no swift-syntax.
/// The macro is E5-S5 and is out of scope. The wrapper uses Swift's static `_enclosingInstance`
/// subscript, so reads and writes reach the enclosing model.
///
/// Not yet: read tracking. An element observes the models that its widget stores in its own fields
/// (`DynamicPropertyStore`). A model reached any other way is not tracked. Precise per-read tracking
/// needs an ambient build context and is deferred to Observation (E5-S3).
@MainActor
@propertyWrapper
public struct Observed<Value> {
    private var stored: Value

    /// Creates the wrapper with the initial value.
    public init(wrappedValue: Value) {
        stored = wrappedValue
    }

    /// Required by the property-wrapper protocol. Access goes through the static subscript below,
    /// so this instance property is never used.
    @available(*, unavailable, message: "@Observed is only valid on an ObservableModel class property")
    public var wrappedValue: Value {
        get { fatalError("unreachable: @Observed reads go through the static subscript") }
        set { fatalError("unreachable: @Observed writes go through the static subscript") }
    }

    /// Reads the stored value. Writes store the value, then notify the enclosing model's observers.
    public static subscript<Model: ObservableModel>(
        _enclosingInstance model: Model,
        wrapped wrappedKeyPath: ReferenceWritableKeyPath<Model, Value>,
        storage storageKeyPath: ReferenceWritableKeyPath<Model, Observed<Value>>
    ) -> Value {
        get { model[keyPath: storageKeyPath].stored }
        set {
            model[keyPath: storageKeyPath].stored = newValue
            model.changeNotifier.notifyListeners()
        }
    }
}
