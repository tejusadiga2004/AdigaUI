/// A widget that passes data down to its subtree (Flutter's ProxyWidget). Its child is built as usual.
@MainActor
public protocol ProxyWidget: Widget {
    /// The subtree below this widget, or `nil` for none.
    var child: (any Widget)? { get }
}

extension ProxyWidget {
    /// Creates a `ProxyElement`. `InheritedWidget` overrides it with `InheritedElement`.
    public func createElement() -> Element {
        ProxyElement(self)
    }
}

/// A proxy widget whose data descendants can read with `BuildContext.dependOnInheritedWidget(of:)`.
/// Descendants that read it rebuild when `updateShouldNotify(_:)` returns `true` for a new widget.
@MainActor
public protocol InheritedWidget: ProxyWidget {
    /// Whether dependents must rebuild after this widget replaces `oldWidget`. Defaults to `true`.
    func updateShouldNotify(_ oldWidget: any InheritedWidget) -> Bool
}

extension InheritedWidget {
    /// Creates an `InheritedElement`.
    public func createElement() -> Element {
        InheritedElement(self)
    }

    /// Default: dependents rebuild whenever the widget is replaced.
    public func updateShouldNotify(_ oldWidget: any InheritedWidget) -> Bool {
        true
    }
}
