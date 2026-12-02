import AdigaFoundation

/// Provides the reading direction to a subtree. Without one above, the direction is `.ltr` (Flutter's Directionality).
public struct Directionality: InheritedWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The direction for the subtree.
    public var direction: TextDirection
    /// The subtree.
    public var child: (any Widget)?

    /// Creates a directionality for `child`.
    public init(key: Key? = nil, direction: TextDirection, child: (any Widget)? = nil) {
        self.key = key
        self.direction = direction
        self.child = child
    }

    /// Rebuilds dependents when the direction changes.
    public func updateShouldNotify(_ oldWidget: any InheritedWidget) -> Bool {
        (oldWidget as? Directionality)?.direction != direction
    }
}

extension BuildContext {
    /// The nearest `Directionality` direction above this context, registering it as a dependency. `.ltr` when none.
    public var textDirection: TextDirection {
        dependOnInheritedWidget(of: Directionality.self)?.direction ?? .ltr
    }
}

/// Insets its child by reading order: `start` is the left in `.ltr` and the right in `.rtl` (Flutter's Padding with
/// EdgeInsetsDirectional). Reads the direction from the nearest `Directionality`.
public struct DirectionalPadding: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The insets, by reading order.
    public var padding: EdgeInsetsDirectional
    /// The child.
    public var child: (any Widget)?

    /// Creates a directional padding around `child`.
    public init(key: Key? = nil, padding: EdgeInsetsDirectional, child: (any Widget)? = nil) {
        self.key = key
        self.padding = padding
        self.child = child
    }

    /// The `Padding` for the direction in effect here.
    public func build(context: any BuildContext) -> any Widget {
        Padding(padding: padding.resolve(context.textDirection), child: child)
    }
}
