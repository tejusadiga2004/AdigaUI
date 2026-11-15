import AdigaFoundation

/// Calls `builder` with its own context, so the closure can read inherited data (Flutter's Builder).
public struct Builder: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Returns the subtree. Called on each build.
    public var builder: @MainActor (any BuildContext) -> any Widget

    /// Creates a builder.
    public init(key: Key? = nil, builder: @escaping @MainActor (any BuildContext) -> any Widget) {
        self.key = key
        self.builder = builder
    }

    public func build(context: any BuildContext) -> any Widget {
        builder(context)
    }
}

/// Rebuilds when `listenable` notifies, and calls `builder` for the subtree (Flutter's ListenableBuilder).
/// The element subscribes on mount and unsubscribes on unmount.
public struct ListenableBuilder: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The notifier to listen to.
    public var listenable: ChangeNotifier
    /// Returns the subtree. Called on each build.
    public var builder: @MainActor (any BuildContext) -> any Widget

    /// Creates a listenable builder.
    public init(
        key: Key? = nil,
        listenable: ChangeNotifier,
        builder: @escaping @MainActor (any BuildContext) -> any Widget
    ) {
        self.key = key
        self.listenable = listenable
        self.builder = builder
    }

    public func build(context: any BuildContext) -> any Widget {
        builder(context)
    }

    /// Creates a `ListenableBuilderElement` that manages the subscription.
    public func createElement() -> Element {
        ListenableBuilderElement(self)
    }
}

/// Element for `ListenableBuilder`. It listens to the current notifier and marks itself dirty on each notification.
@MainActor
final class ListenableBuilderElement: ComponentElement {
    private var subscription: (notifier: ChangeNotifier, id: ChangeNotifier.ListenerID)?

    public override func performMount() {
        super.performMount()
        subscribe()
    }

    public override func performUpdate(oldWidget: any Widget) {
        super.performUpdate(oldWidget: oldWidget)
        subscribe()
    }

    public override func performUnmount() {
        unsubscribe()
        super.performUnmount()
    }

    /// Listens to the notifier in the current widget, replacing an older subscription to another notifier.
    private func subscribe() {
        guard let listenable = (widget as? ListenableBuilder)?.listenable else { return }
        if let subscription, subscription.notifier === listenable {
            return
        }
        unsubscribe()
        let id = listenable.addListener { [weak self] in
            self?.markNeedsBuild()
        }
        subscription = (listenable, id)
    }

    private func unsubscribe() {
        if let subscription {
            subscription.notifier.removeListener(subscription.id)
            self.subscription = nil
        }
    }
}
