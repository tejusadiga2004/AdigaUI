import AdigaFoundation

/// The widget at the top of every app tree. Its render object is a `RenderView`, and its child is the app widget.
///
/// `runApp` wraps the app widget in a `RootWidget` and mounts it. Apps do not normally construct one.
///
/// Not yet: a configuration for the view (padding, background), and more than one view.
public struct RootWidget: SingleChildRenderObjectWidget {
    /// Identity among siblings. The root is never a sibling, so this is normally `nil`.
    public var key: Key?
    /// The app widget.
    public var child: (any Widget)?

    /// Creates a root wrapping `child`.
    public init(key: Key? = nil, child: (any Widget)? = nil) {
        self.key = key
        self.child = child
    }

    /// Creates the `RenderView` that is the root of the render tree.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderView()
    }

    /// The view has no configuration from the widget yet, so there is nothing to push.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {}
}
