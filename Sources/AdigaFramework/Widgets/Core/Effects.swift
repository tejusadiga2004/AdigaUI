import AdigaFoundation
import AdigaGraphics

/// Paints its child with `opacity`, from 0 (hidden) to 1 (opaque) (Flutter's Opacity). See `RenderOpacity`.
public struct Opacity: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The opacity, from 0 to 1.
    public var opacity: Double
    /// The child.
    public var child: (any Widget)?

    /// Creates an opacity widget.
    public init(key: Key? = nil, opacity: Double, child: (any Widget)? = nil) {
        self.key = key
        self.opacity = opacity
        self.child = child
    }

    /// Creates a `RenderOpacity` with this opacity.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderOpacity(opacity: opacity)
    }

    /// Pushes the opacity into an existing `RenderOpacity`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        (renderObject as? RenderOpacity)?.opacity = opacity
    }
}

/// Clips its child to its own rectangle (Flutter's ClipRect). See `RenderClipRect`.
public struct ClipRect: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The child.
    public var child: (any Widget)?

    /// Creates a rectangular clip.
    public init(key: Key? = nil, child: (any Widget)? = nil) {
        self.key = key
        self.child = child
    }

    /// Creates a `RenderClipRect`.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderClipRect()
    }

    /// Nothing to update.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {}
}

/// Clips its child to a rounded rectangle of `radius` (Flutter's ClipRRect). See `RenderClipRRect`.
public struct ClipRRect: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Corner radius in logical points.
    public var radius: Double
    /// The child.
    public var child: (any Widget)?

    /// Creates a rounded clip.
    public init(key: Key? = nil, radius: Double, child: (any Widget)? = nil) {
        self.key = key
        self.radius = radius
        self.child = child
    }

    /// Creates a `RenderClipRRect` with this radius.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderClipRRect(radius: radius)
    }

    /// Pushes the radius into an existing `RenderClipRRect`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        (renderObject as? RenderClipRRect)?.radius = radius
    }
}

/// Paints its child with a matrix about `pivot` (default: the top-left corner, as Flutter's Transform). See
/// `RenderTransform`.
public struct Transform: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The transform.
    public var matrix: Matrix4
    /// The point the matrix turns or scales about, as an alignment in the child's box.
    public var pivot: Alignment
    /// The child.
    public var child: (any Widget)?

    /// Creates a transform.
    public init(key: Key? = nil, matrix: Matrix4, pivot: Alignment = .topLeft, child: (any Widget)? = nil) {
        self.key = key
        self.matrix = matrix
        self.pivot = pivot
        self.child = child
    }

    /// Creates a `RenderTransform` with this matrix and pivot.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderTransform(matrix: matrix, pivot: pivot)
    }

    /// Pushes the matrix and pivot into an existing `RenderTransform`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let transform = renderObject as? RenderTransform else { return }
        transform.matrix = matrix
        transform.pivot = pivot
    }
}

/// Fills its area with a color, draws a border with rounded corners, and casts an optional shadow (Flutter's
/// DecoratedBox, M1 subset). Gradients and per-side borders are not yet supported. See `RenderDecoratedBox`.
public struct DecoratedBox: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Fill color, or nil for none.
    public var color: Color?
    /// Corner radius in logical points.
    public var cornerRadius: Double
    /// Border width in logical points. Zero draws no border.
    public var borderWidth: Double
    /// Border color.
    public var borderColor: Color
    /// Drop shadow cast by the box's rectangle, or nil for none.
    public var shadow: Shadow?
    /// The child.
    public var child: (any Widget)?

    /// Creates a decorated box.
    public init(
        key: Key? = nil,
        color: Color? = nil,
        cornerRadius: Double = 0,
        borderWidth: Double = 0,
        borderColor: Color = .black,
        shadow: Shadow? = nil,
        child: (any Widget)? = nil
    ) {
        self.key = key
        self.color = color
        self.cornerRadius = cornerRadius
        self.borderWidth = borderWidth
        self.borderColor = borderColor
        self.shadow = shadow
        self.child = child
    }

    /// Creates a `RenderDecoratedBox` with these properties.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderDecoratedBox(
            color: color, cornerRadius: cornerRadius, borderWidth: borderWidth, borderColor: borderColor,
            shadow: shadow)
    }

    /// Pushes these properties into an existing `RenderDecoratedBox`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let box = renderObject as? RenderDecoratedBox else { return }
        box.color = color
        box.cornerRadius = cornerRadius
        box.borderWidth = borderWidth
        box.borderColor = borderColor
        box.shadow = shadow
    }
}

/// Clips its child to `path` in the box's coordinates (Flutter's ClipPath). See `RenderClipPath`.
public struct ClipPath: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The clip path, relative to the box's top-left corner.
    public var path: Path
    /// The child.
    public var child: (any Widget)?

    /// Creates a path clip.
    public init(key: Key? = nil, path: Path, child: (any Widget)? = nil) {
        self.key = key
        self.path = path
        self.child = child
    }

    /// Creates a `RenderClipPath` with this path.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderClipPath(path: path)
    }

    /// Pushes the path into an existing `RenderClipPath`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        (renderObject as? RenderClipPath)?.path = path
    }
}

/// Filters what is painted behind its child (Flutter's BackdropFilter). See `RenderBackdropFilter`.
public struct BackdropFilter: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The filter applied to the backdrop.
    public var filter: ImageFilter
    /// The child.
    public var child: (any Widget)?

    /// Creates a backdrop filter.
    public init(key: Key? = nil, filter: ImageFilter, child: (any Widget)? = nil) {
        self.key = key
        self.filter = filter
        self.child = child
    }

    /// Creates a `RenderBackdropFilter` with this filter.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderBackdropFilter(filter: filter)
    }

    /// Pushes the filter into an existing `RenderBackdropFilter`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        (renderObject as? RenderBackdropFilter)?.filter = filter
    }
}
