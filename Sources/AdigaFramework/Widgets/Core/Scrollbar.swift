import AdigaFoundation

/// A scrollbar that shows where a `ScrollController` is in its scroll range (Flutter's Scrollbar). Vertical by default: it
/// takes the full height its parent gives it and is `8` points wide. Horizontal takes the full width and is `8` points
/// tall. It draws nothing when the content fits the viewport. Dragging the thumb is handled by the `ScrollView`.
public struct Scrollbar: LeafRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The controller whose position the bar shows.
    public var controller: ScrollController
    /// The axis the bar runs along: vertical (on a right edge) or horizontal (on a bottom edge).
    public var axis: Axis

    /// Creates a scrollbar for `controller`.
    public init(key: Key? = nil, controller: ScrollController, axis: Axis = .vertical) {
        self.key = key
        self.controller = controller
        self.axis = axis
    }

    /// Creates a `RenderScrollbar` for this controller.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderScrollbar(controller: controller, axis: axis)
    }

    /// Points an existing `RenderScrollbar` at this controller and axis.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let bar = renderObject as? RenderScrollbar else { return }
        bar.controller = controller
        bar.axis = axis
    }
}
