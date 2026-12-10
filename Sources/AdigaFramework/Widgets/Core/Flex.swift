import AdigaFoundation

/// Lays its children out along `direction` (Flutter's Flex).
///
/// The element layer reconciles the children: `MultiChildRenderObjectElement` inserts, moves and removes their
/// render objects. `RenderFlex.setChildren(_:)` is a direct render-tree API for code without elements.
public struct Flex: MultiChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The main axis.
    public var direction: Axis
    /// Whether the box fills the main axis it is offered, or only takes what its children use.
    public var mainAxisSize: MainAxisSize
    /// Where the children sit along the main axis when there is space left over.
    public var mainAxisAlignment: MainAxisAlignment
    /// Where each child sits across the cross axis, and whether it is stretched there.
    public var crossAxisAlignment: CrossAxisAlignment
    /// The fixed gap between neighbouring children along the main axis.
    public var spacing: Double
    /// The children, in order.
    public var children: [any Widget]

    /// Creates a flex widget.
    public init(
        key: Key? = nil,
        direction: Axis,
        mainAxisSize: MainAxisSize = .max,
        mainAxisAlignment: MainAxisAlignment = .start,
        crossAxisAlignment: CrossAxisAlignment = .start,
        spacing: Double = 0,
        children: [any Widget] = []
    ) {
        self.key = key
        self.direction = direction
        self.mainAxisSize = mainAxisSize
        self.mainAxisAlignment = mainAxisAlignment
        self.crossAxisAlignment = crossAxisAlignment
        self.spacing = spacing
        self.children = children
    }

    /// Creates a flex widget whose children come from a result-builder block.
    public init(
        key: Key? = nil,
        direction: Axis,
        mainAxisSize: MainAxisSize = .max,
        mainAxisAlignment: MainAxisAlignment = .start,
        crossAxisAlignment: CrossAxisAlignment = .start,
        spacing: Double = 0,
        @WidgetBuilder content: () -> [any Widget]
    ) {
        self.key = key
        self.direction = direction
        self.mainAxisSize = mainAxisSize
        self.mainAxisAlignment = mainAxisAlignment
        self.crossAxisAlignment = crossAxisAlignment
        self.spacing = spacing
        self.children = content()
    }

    /// Creates a `RenderFlex` along `direction`.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderFlex(
            direction: direction, mainAxisSize: mainAxisSize, mainAxisAlignment: mainAxisAlignment,
            crossAxisAlignment: crossAxisAlignment, spacing: spacing)
    }

    /// Sets the axis, sizes and alignments on an existing `RenderFlex`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let flex = renderObject as? RenderFlex else { return }
        flex.direction = direction
        flex.mainAxisSize = mainAxisSize
        flex.mainAxisAlignment = mainAxisAlignment
        flex.crossAxisAlignment = crossAxisAlignment
        flex.spacing = spacing
    }
}

/// Lays its children out left to right (Flutter's Row). A `Flex` with the horizontal axis.
public struct Row: MultiChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Where the children sit along the row when there is space left over.
    public var mainAxisAlignment: MainAxisAlignment
    /// Where each child sits vertically, and whether it is stretched to the row's height.
    public var crossAxisAlignment: CrossAxisAlignment
    /// The fixed gap between neighbouring children.
    public var spacing: Double
    /// The children, in order from left to right.
    public var children: [any Widget]

    /// Creates a row widget.
    public init(
        key: Key? = nil,
        mainAxisAlignment: MainAxisAlignment = .start,
        crossAxisAlignment: CrossAxisAlignment = .start,
        spacing: Double = 0,
        children: [any Widget] = []
    ) {
        self.key = key
        self.mainAxisAlignment = mainAxisAlignment
        self.crossAxisAlignment = crossAxisAlignment
        self.spacing = spacing
        self.children = children
    }

    /// Creates a row whose children come from a result-builder block.
    public init(
        key: Key? = nil,
        mainAxisAlignment: MainAxisAlignment = .start,
        crossAxisAlignment: CrossAxisAlignment = .start,
        spacing: Double = 0,
        @WidgetBuilder content: () -> [any Widget]
    ) {
        self.key = key
        self.mainAxisAlignment = mainAxisAlignment
        self.crossAxisAlignment = crossAxisAlignment
        self.spacing = spacing
        self.children = content()
    }

    /// Creates a horizontal `RenderFlex`.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderFlex(
            direction: .horizontal, mainAxisAlignment: mainAxisAlignment, crossAxisAlignment: crossAxisAlignment,
            spacing: spacing)
    }

    /// Keeps the axis horizontal and updates the alignments on an existing `RenderFlex`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let flex = renderObject as? RenderFlex else { return }
        flex.direction = .horizontal
        flex.mainAxisAlignment = mainAxisAlignment
        flex.crossAxisAlignment = crossAxisAlignment
        flex.spacing = spacing
    }
}

/// Lays its children out top to bottom (Flutter's Column). A `Flex` with the vertical axis.
public struct Column: MultiChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Whether the column fills the height it is offered, or only takes what its children use.
    public var mainAxisSize: MainAxisSize
    /// Where the children sit along the column when there is space left over.
    public var mainAxisAlignment: MainAxisAlignment
    /// Where each child sits horizontally, and whether it is stretched to the column's width.
    public var crossAxisAlignment: CrossAxisAlignment
    /// The fixed gap between neighbouring children.
    public var spacing: Double
    /// The children, in order from top to bottom.
    public var children: [any Widget]

    /// Creates a column widget.
    public init(
        key: Key? = nil,
        mainAxisSize: MainAxisSize = .max,
        mainAxisAlignment: MainAxisAlignment = .start,
        crossAxisAlignment: CrossAxisAlignment = .start,
        spacing: Double = 0,
        children: [any Widget] = []
    ) {
        self.key = key
        self.mainAxisSize = mainAxisSize
        self.mainAxisAlignment = mainAxisAlignment
        self.crossAxisAlignment = crossAxisAlignment
        self.spacing = spacing
        self.children = children
    }

    /// Creates a column whose children come from a result-builder block.
    public init(
        key: Key? = nil,
        mainAxisSize: MainAxisSize = .max,
        mainAxisAlignment: MainAxisAlignment = .start,
        crossAxisAlignment: CrossAxisAlignment = .start,
        spacing: Double = 0,
        @WidgetBuilder content: () -> [any Widget]
    ) {
        self.key = key
        self.mainAxisSize = mainAxisSize
        self.mainAxisAlignment = mainAxisAlignment
        self.crossAxisAlignment = crossAxisAlignment
        self.spacing = spacing
        self.children = content()
    }

    /// Creates a vertical `RenderFlex`.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderFlex(
            direction: .vertical, mainAxisSize: mainAxisSize, mainAxisAlignment: mainAxisAlignment,
            crossAxisAlignment: crossAxisAlignment, spacing: spacing)
    }

    /// Keeps the axis vertical and updates the sizes and alignments on an existing `RenderFlex`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let flex = renderObject as? RenderFlex else { return }
        flex.direction = .vertical
        flex.mainAxisSize = mainAxisSize
        flex.mainAxisAlignment = mainAxisAlignment
        flex.crossAxisAlignment = crossAxisAlignment
        flex.spacing = spacing
    }
}
