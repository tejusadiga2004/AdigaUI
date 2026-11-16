/// Rebuilds its subtree when `model` changes, for a model whose properties are `@Observed` (Flutter's
/// ListenableBuilder, for `ObservableModel`). Reads that happen in `builder` are not tracked one by one:
/// any `@Observed` write in the model rebuilds the subtree (E5-S3-T2).
public struct ObservationBuilder: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The model to observe.
    public var model: any ObservableModel
    /// Returns the subtree. Called on each rebuild.
    public var builder: @MainActor (any BuildContext) -> any Widget

    /// Creates an observation builder.
    public init(
        key: Key? = nil,
        model: any ObservableModel,
        builder: @escaping @MainActor (any BuildContext) -> any Widget
    ) {
        self.key = key
        self.model = model
        self.builder = builder
    }

    /// Builds a `ListenableBuilder` on the model's change notifier. That builder subscribes and rebuilds.
    public func build(context: any BuildContext) -> any Widget {
        ListenableBuilder(listenable: model.changeNotifier, builder: builder)
    }
}
