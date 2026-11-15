/// The handle a widget receives while building (Design §4.3).
///
/// Minimal for M1. `Element` is the only conformer. Not yet: `dependOnInheritedWidget`,
/// `findAncestor…` lookups, and `size` (E4-S2-T3, E4-S3-T2).
@MainActor
public protocol BuildContext: AnyObject {
    /// The widget currently configuring this element.
    var widget: any Widget { get }

    /// `true` from mount until unmount.
    var mounted: Bool { get }

    /// The render object of the nearest render-object element above this one, or `nil`.
    func findAncestorRenderObject() -> RenderObject?
}
