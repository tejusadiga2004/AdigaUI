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
    /// How the children are distributed along each run.
    public var alignment: WrapAlignment
    /// How the runs are distributed across the cross axis.
    public var runAlignment: WrapAlignment
    /// Where each child sits across its run.
    public var crossAlignment: WrapCrossAlignment
    /// The children, in order.
    public var children: [any Widget]

    /// Creates a wrap.
    public init(
        key: Key? = nil,
        direction: Axis = .horizontal,
        spacing: Double = 0,
        runSpacing: Double = 0,
        alignment: WrapAlignment = .start,
        runAlignment: WrapAlignment = .start,
        crossAlignment: WrapCrossAlignment = .start,
        children: [any Widget] = []
    ) {
        self.key = key
        self.direction = direction
        self.spacing = spacing
        self.runSpacing = runSpacing
        self.alignment = alignment
        self.runAlignment = runAlignment
        self.crossAlignment = crossAlignment
        self.children = children
    }

    /// Creates a `RenderWrap` with these settings.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderWrap(
            direction: direction, spacing: spacing, runSpacing: runSpacing, alignment: alignment,
            runAlignment: runAlignment, crossAlignment: crossAlignment)
    }

    /// Pushes the settings into an existing `RenderWrap`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let wrap = renderObject as? RenderWrap else { return }
        wrap.direction = direction
        wrap.spacing = spacing
        wrap.runSpacing = runSpacing
        wrap.alignment = alignment
        wrap.runAlignment = runAlignment
        wrap.crossAlignment = crossAlignment
    }
}
