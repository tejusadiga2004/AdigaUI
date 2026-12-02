import AdigaFoundation
import AdigaGraphics

/// Paints its child through a colour filter and an image filter (Flutter's ColorFiltered and ImageFiltered in one
/// widget). Layout and hit testing are the child's. See `RenderFiltered`.
public struct Filtered: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The per-pixel colour transform, or nil.
    public var colorFilter: ColorFilter?
    /// The image filter, such as a blur, or nil.
    public var imageFilter: ImageFilter?
    /// The child.
    public var child: (any Widget)?

    /// Creates a filtered widget.
    public init(
        key: Key? = nil, colorFilter: ColorFilter? = nil, imageFilter: ImageFilter? = nil, child: (any Widget)? = nil
    ) {
        self.key = key
        self.colorFilter = colorFilter
        self.imageFilter = imageFilter
        self.child = child
    }

    /// Creates a `RenderFiltered` with these filters.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderFiltered(colorFilter: colorFilter, imageFilter: imageFilter)
    }

    /// Pushes the filters into an existing `RenderFiltered`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let box = renderObject as? RenderFiltered else { return }
        box.colorFilter = colorFilter
        box.imageFilter = imageFilter
    }
}

/// Gives its child its ideal size on the chosen axes (SwiftUI's `fixedSize`). See `RenderFixedSize`.
public struct FixedSize: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Whether the child takes its ideal width.
    public var horizontal: Bool
    /// Whether the child takes its ideal height.
    public var vertical: Bool
    /// The child.
    public var child: (any Widget)?

    /// Creates a fixed-size widget.
    public init(key: Key? = nil, horizontal: Bool = true, vertical: Bool = true, child: (any Widget)? = nil) {
        self.key = key
        self.horizontal = horizontal
        self.vertical = vertical
        self.child = child
    }

    /// Creates a `RenderFixedSize`.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderFixedSize(horizontal: horizontal, vertical: vertical)
    }

    /// Pushes the axes into an existing `RenderFixedSize`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let box = renderObject as? RenderFixedSize else { return }
        box.horizontal = horizontal
        box.vertical = vertical
    }
}

/// Places its child's centre at a point inside the space the parent gives (SwiftUI's `position`). See
/// `RenderPositionedAt`.
public struct PositionedAt: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The horizontal position of the child's centre.
    public var x: Double
    /// The vertical position of the child's centre.
    public var y: Double
    /// The child.
    public var child: (any Widget)?

    /// Creates a widget that centres `child` at (`x`, `y`).
    public init(key: Key? = nil, x: Double, y: Double, child: (any Widget)? = nil) {
        self.key = key
        self.x = x
        self.y = y
        self.child = child
    }

    /// Creates a `RenderPositionedAt`.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderPositionedAt(x: x, y: y)
    }

    /// Pushes the point into an existing `RenderPositionedAt`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let box = renderObject as? RenderPositionedAt else { return }
        box.x = x
        box.y = y
    }
}
