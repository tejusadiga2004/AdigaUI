import AdigaFoundation

/// The shapes a widget can be clipped to, as in SwiftUI's `clipShape`.
public enum ClipShape: Sendable {
    /// The oval inscribed in the widget's box.
    case circle
}

/// Clips its child to the oval inscribed in its box (Flutter's ClipOval). See `RenderClipOval`.
public struct ClipOval: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The child.
    public var child: (any Widget)?

    /// Creates the widget.
    public init(key: Key? = nil, child: (any Widget)? = nil) {
        self.key = key
        self.child = child
    }

    /// Creates a `RenderClipOval`.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderClipOval()
    }

    /// Nothing to update: the oval depends only on the box's size.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {}
}
