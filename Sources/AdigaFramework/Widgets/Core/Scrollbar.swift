import AdigaFoundation

/// A vertical scrollbar that shows where a `ScrollController` is in its scroll range (Flutter's Scrollbar, vertical
/// subset). It takes the full height its parent gives it and is `8` points wide.
///
/// It draws nothing when the content fits the viewport. Dragging the thumb needs the gesture arena (E13).
public struct Scrollbar: LeafRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The controller whose position the bar shows.
    public var controller: ScrollController

    /// Creates a scrollbar for `controller`.
    public init(key: Key? = nil, controller: ScrollController) {
        self.key = key
        self.controller = controller
    }

    /// Creates a `RenderScrollbar` for this controller.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderScrollbar(controller: controller)
    }

    /// Points an existing `RenderScrollbar` at this controller.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        (renderObject as? RenderScrollbar)?.controller = controller
    }
}
