import AdigaFoundation

/// Gives its child a width and height (Flutter's SizedBox).
///
/// A tight box (the default, `init`) forces the child to exactly `width` by `height`. A nil dimension is
/// left to the parent. A loose box (`SizedBox.loose`) uses the dimensions as maxima, so the child may be smaller.
/// Both kinds are clamped into the parent's constraints.
///
/// `SizedBox.expand` takes all the space the parent offers, and `SizedBox.shrink` takes none (Flutter's shorthands).
public struct SizedBox: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The width, or nil to leave it to the parent.
    public var width: Double?
    /// The height, or nil to leave it to the parent.
    public var height: Double?
    /// True for a tight box (the child is forced to the size), false for a loose box (the size is a maximum).
    public var isTight: Bool
    /// The child, or nil for an empty box.
    public var child: (any Widget)?

    /// A box that takes all the space its parent offers, in both directions (Flutter's `SizedBox.expand`).
    public static func expand(key: Key? = nil, child: (any Widget)? = nil) -> SizedBox {
        SizedBox(key: key, width: .infinity, height: .infinity, child: child)
    }

    /// A box with no size of its own, so it takes the smallest size its parent allows (Flutter's `SizedBox.shrink`).
    public static func shrink(key: Key? = nil, child: (any Widget)? = nil) -> SizedBox {
        SizedBox(key: key, width: 0, height: 0, child: child)
    }

    /// Creates a tight box that forces its child to `width` by `height`.
    public init(key: Key? = nil, width: Double? = nil, height: Double? = nil, child: (any Widget)? = nil) {
        self.key = key
        self.width = width
        self.height = height
        self.isTight = true
        self.child = child
    }

    /// Creates a loose box whose `width` and `height` are maxima. The child may be smaller.
    public static func loose(
        key: Key? = nil,
        width: Double? = nil,
        height: Double? = nil,
        child: (any Widget)? = nil
    ) -> SizedBox {
        var box = SizedBox(key: key, width: width, height: height, child: child)
        box.isTight = false
        return box
    }

    /// The constraints this widget adds to the parent's.
    var additionalConstraints: BoxConstraints {
        BoxConstraints(
            minWidth: isTight ? (width ?? 0) : 0,
            maxWidth: width ?? .infinity,
            minHeight: isTight ? (height ?? 0) : 0,
            maxHeight: height ?? .infinity
        )
    }

    /// Creates a `RenderConstrainedBox` with this widget's constraints.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderConstrainedBox(additionalConstraints: additionalConstraints)
    }

    /// Pushes the constraints into an existing `RenderConstrainedBox`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        (renderObject as? RenderConstrainedBox)?.additionalConstraints = additionalConstraints
    }
}
