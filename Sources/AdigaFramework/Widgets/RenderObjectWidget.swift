/// A widget that owns a `RenderObject` (Design §4.2, §5.1).
///
/// The element creates the render object on mount, calls `updateRenderObject` on each update,
/// and attaches the render object to its nearest render-object ancestor.
/// Choose one of the three child-shape sub-protocols, which supply `createElement()`.
@MainActor
public protocol RenderObjectWidget: Widget {
    /// Creates the render object for a new element.
    func createRenderObject(context: any BuildContext) -> RenderObject

    /// Pushes this widget's configuration into an existing render object.
    func updateRenderObject(context: any BuildContext, renderObject: RenderObject)
}

/// A render-object widget with no children.
@MainActor
public protocol LeafRenderObjectWidget: RenderObjectWidget {}

extension LeafRenderObjectWidget {
    /// Creates a `LeafRenderObjectElement`.
    public func createElement() -> Element {
        LeafRenderObjectElement(self)
    }
}

/// A render-object widget with at most one child.
@MainActor
public protocol SingleChildRenderObjectWidget: RenderObjectWidget {
    /// The child widget, or `nil` for none.
    var child: (any Widget)? { get }
}

extension SingleChildRenderObjectWidget {
    /// Creates a `SingleChildRenderObjectElement`.
    public func createElement() -> Element {
        SingleChildRenderObjectElement(self)
    }
}

/// A render-object widget with an ordered list of children.
@MainActor
public protocol MultiChildRenderObjectWidget: RenderObjectWidget {
    /// The child widgets, in order.
    var children: [any Widget] { get }
}

extension MultiChildRenderObjectWidget {
    /// Creates a `MultiChildRenderObjectElement`.
    public func createElement() -> Element {
        MultiChildRenderObjectElement(self)
    }
}
