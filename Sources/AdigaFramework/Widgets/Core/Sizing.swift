import AdigaFoundation
/// Gives its child a width-to-height ratio within its constraints (Flutter's AspectRatio). See `RenderAspectRatio`.
public struct AspectRatio: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Width over height. Must be positive.
    public var aspectRatio: Double
    /// The child.
    public var child: (any Widget)?

    /// Creates an aspect-ratio box.
    public init(key: Key? = nil, aspectRatio: Double, child: (any Widget)? = nil) {
        precondition(aspectRatio > 0, "aspectRatio must be positive")
        self.key = key
        self.aspectRatio = aspectRatio
        self.child = child
    }

    /// Creates a `RenderAspectRatio` with this ratio.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderAspectRatio(aspectRatio: aspectRatio)
    }

    /// Pushes the ratio into an existing `RenderAspectRatio`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        (renderObject as? RenderAspectRatio)?.aspectRatio = aspectRatio
    }
}

/// Scales its child to fit its box by `fit` and centers it (Flutter's FittedBox). See `RenderFittedBox`.
public struct FittedBox: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// How the child scales.
    public var fit: BoxFit
    /// Where the scaled child sits in the box.
    public var alignment: Alignment
    /// The child.
    public var child: (any Widget)?

    /// Creates a fitted box.
    public init(key: Key? = nil, fit: BoxFit = .contain, alignment: Alignment = .center, child: (any Widget)? = nil) {
        self.key = key
        self.fit = fit
        self.alignment = alignment
        self.child = child
    }

    /// Creates a `RenderFittedBox` with this fit and alignment.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderFittedBox(fit: fit, alignment: alignment)
    }

    /// Pushes the fit and alignment into an existing `RenderFittedBox`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let box = renderObject as? RenderFittedBox else { return }
        box.fit = fit
        box.alignment = alignment
    }
}
