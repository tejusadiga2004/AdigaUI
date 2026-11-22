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

    /// Called once, when the element mounts, after `@State` storage is in place and before the first build.
    /// Writes to `@State` here are allowed and show up in that first build. Default: does nothing.
    func initState(context: any BuildContext)

    /// Called once, when the element unmounts, before its `@State` storage is released. Default: does nothing.
    func dispose(context: any BuildContext)
}

extension ComponentWidget {
    /// Creates a `ComponentElement`.
    public func createElement() -> Element {
        ComponentElement(self)
    }

    /// Default: nothing to set up.
    public func initState(context: any BuildContext) {}

    /// Default: nothing to tear down.
    public func dispose(context: any BuildContext) {}
}
