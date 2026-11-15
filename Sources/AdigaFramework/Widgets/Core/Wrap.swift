/// Lays its children out in runs that wrap when the next child would not fit (Flutter's Wrap, M1 subset).
/// See `RenderWrap`.
public struct Wrap: MultiChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Main axis of each run.
    public var direction: Axis
    /// Space between children in a run, in logical points.
    public var spacing: Double
    /// Space between runs, in logical points.
    public var runSpacing: Double
    /// The children, in order.
    public var children: [any Widget]

    /// Creates a wrap.
    public init(
        key: Key? = nil,
        direction: Axis = .horizontal,
        spacing: Double = 0,
        runSpacing: Double = 0,
        children: [any Widget] = []
    ) {
        self.key = key
        self.direction = direction
        self.spacing = spacing
        self.runSpacing = runSpacing
        self.children = children
    }

    /// Creates a `RenderWrap` with these settings.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderWrap(direction: direction, spacing: spacing, runSpacing: runSpacing)
    }

    /// Pushes the settings into an existing `RenderWrap`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let wrap = renderObject as? RenderWrap else { return }
        wrap.direction = direction
        wrap.spacing = spacing
        wrap.runSpacing = runSpacing
    }
}
