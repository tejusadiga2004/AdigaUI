import AdigaFoundation

/// Positions its child inside itself at `alignment` (Flutter's Align).
///
/// See `RenderAlign` for sizing: the box fills its constraints unless a factor is set or the constraint is unbounded.
public struct Align: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Where the child sits, with x and y in -1...1.
    public var alignment: Alignment
    /// Width as a multiple of the child's width, or nil.
    public var widthFactor: Double?
    /// Height as a multiple of the child's height, or nil.
    public var heightFactor: Double?
    /// The child, or nil for an empty box.
    public var child: (any Widget)?

    /// Creates an align widget.
    public init(
        key: Key? = nil,
        alignment: Alignment = .center,
        widthFactor: Double? = nil,
        heightFactor: Double? = nil,
        child: (any Widget)? = nil
    ) {
        self.key = key
        self.alignment = alignment
        self.widthFactor = widthFactor
        self.heightFactor = heightFactor
        self.child = child
    }

    /// Creates a `RenderAlign` with this configuration.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderAlign(alignment: alignment, widthFactor: widthFactor, heightFactor: heightFactor)
    }

    /// Pushes the configuration into an existing `RenderAlign`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let align = renderObject as? RenderAlign else { return }
        align.alignment = alignment
        align.widthFactor = widthFactor
        align.heightFactor = heightFactor
    }
}

/// Centers its child (Flutter's Center). Same as `Align` with `.center`.
public struct Center: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Width as a multiple of the child's width, or nil.
    public var widthFactor: Double?
    /// Height as a multiple of the child's height, or nil.
    public var heightFactor: Double?
    /// The child, or nil for an empty box.
    public var child: (any Widget)?

    /// Creates a center widget.
    public init(
        key: Key? = nil,
        widthFactor: Double? = nil,
        heightFactor: Double? = nil,
        child: (any Widget)? = nil
    ) {
        self.key = key
        self.widthFactor = widthFactor
        self.heightFactor = heightFactor
        self.child = child
    }

    /// Creates a `RenderAlign` centered on both axes.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderAlign(alignment: .center, widthFactor: widthFactor, heightFactor: heightFactor)
    }

    /// Pushes the factors into an existing `RenderAlign`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let align = renderObject as? RenderAlign else { return }
        align.alignment = .center
        align.widthFactor = widthFactor
        align.heightFactor = heightFactor
    }
}
