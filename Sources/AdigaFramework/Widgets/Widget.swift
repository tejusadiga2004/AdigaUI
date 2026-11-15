/// An immutable, cheap description of part of the UI (Design §4.1, §4.2).
///
/// Widgets are value types. Each widget makes one element when it is first mounted; later
/// widgets of the same type and key update that element in place (see `canUpdate`).
@MainActor
public protocol Widget {
    /// Identity among siblings. `nil` means the widget matches by type and position only.
    var key: Key? { get }

    /// Creates the element that will hold this widget in the tree.
    func createElement() -> Element
}

extension Widget {
    /// Default: no key.
    public var key: Key? { nil }
}

/// Whether `newWidget` may update an element configured by `oldWidget`:
/// the same dynamic type and equal keys (Design §4.2, `canUpdate`).
@MainActor
public func canUpdate(_ oldWidget: any Widget, _ newWidget: any Widget) -> Bool {
    ObjectIdentifier(type(of: oldWidget)) == ObjectIdentifier(type(of: newWidget))
        && oldWidget.key == newWidget.key
}

/// A widget that composes other widgets by building a subtree (Design §4.2).
///
/// Replaces Flutter's Stateless and Stateful widgets. Stateful behavior comes from `@State` and
/// `@Observed` properties (see State/). Not yet: user `initState`/`dispose` hooks (E5-S2-T5).
@MainActor
public protocol ComponentWidget: Widget {
    /// Describes this widget's subtree. Called on mount, on update, and on `Element.rebuild()`.
    func build(context: any BuildContext) -> any Widget
}

extension ComponentWidget {
    /// Creates a `ComponentElement`.
    public func createElement() -> Element {
        ComponentElement(self)
    }
}
