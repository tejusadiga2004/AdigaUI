/// The handle a widget receives while building (Design §4.3).
///
/// `Element` is the only conformer. Not yet: `size` (E4-S2-T3 is done; the render-size API is later).
@MainActor
public protocol BuildContext: AnyObject {
    /// The widget currently configuring this element.
    var widget: any Widget { get }

    /// `true` from mount until unmount.
    var mounted: Bool { get }

    /// The render object of the nearest render-object element above this one, or `nil`.
    func findAncestorRenderObject() -> RenderObject?

    /// The nearest ancestor element that satisfies `predicate`, or `nil`.
    func findAncestorElement(where predicate: (Element) -> Bool) -> Element?

    /// The nearest `InheritedWidget` of type `T` above this element. The element rebuilds when that widget changes.
    func dependOnInheritedWidget<T: InheritedWidget>(of type: T.Type) -> T?
}
