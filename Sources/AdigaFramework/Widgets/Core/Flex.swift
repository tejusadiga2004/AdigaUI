import AdigaFoundation

/// Lays its children out along `direction` (Flutter's Flex).
///
/// The element layer reconciles the children: `MultiChildRenderObjectElement` inserts, moves and removes their
/// render objects. `RenderFlex.setChildren(_:)` is a direct render-tree API for code without elements.
/// Not yet: flex factors on the widget (`Expanded`, `Flexible`), main and cross alignment.
public struct Flex: MultiChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The main axis.
    public var direction: Axis
    /// Whether the box fills the main axis it is offered, or only takes what its children use.
    public var mainAxisSize: MainAxisSize
    /// The children, in order.
    public var children: [any Widget]

    /// Creates a flex widget.
    public init(key: Key? = nil, direction: Axis, mainAxisSize: MainAxisSize = .max, children: [any Widget] = []) {
        self.key = key
        self.direction = direction
        self.mainAxisSize = mainAxisSize
        self.children = children
    }

    /// Creates a flex widget whose children come from a result-builder block.
    public init(
        key: Key? = nil, direction: Axis, mainAxisSize: MainAxisSize = .max, @WidgetBuilder content: () -> [any Widget]
    ) {
        self.key = key
        self.direction = direction
        self.mainAxisSize = mainAxisSize
        self.children = content()
    }

    /// Creates a `RenderFlex` along `direction`.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderFlex(direction: direction, mainAxisSize: mainAxisSize)
    }

    /// Sets the main axis and main-axis size on an existing `RenderFlex`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let flex = renderObject as? RenderFlex else { return }
        flex.direction = direction
        flex.mainAxisSize = mainAxisSize
    }
}

/// Lays its children out left to right (Flutter's Row). A `Flex` with the horizontal axis.
public struct Row: MultiChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The children, in order from left to right.
    public var children: [any Widget]

    /// Creates a row widget.
    public init(key: Key? = nil, children: [any Widget] = []) {
        self.key = key
        self.children = children
    }

    /// Creates a row whose children come from a result-builder block.
    public init(key: Key? = nil, @WidgetBuilder content: () -> [any Widget]) {
        self.key = key
        self.children = content()
    }

    /// Creates a horizontal `RenderFlex`.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderFlex(direction: .horizontal)
    }

    /// Keeps the axis horizontal on an existing `RenderFlex`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        (renderObject as? RenderFlex)?.direction = .horizontal
    }
}

/// Lays its children out top to bottom (Flutter's Column). A `Flex` with the vertical axis.
public struct Column: MultiChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Whether the column fills the height it is offered, or only takes what its children use.
    public var mainAxisSize: MainAxisSize
    /// The children, in order from top to bottom.
    public var children: [any Widget]

    /// Creates a column widget.
    public init(key: Key? = nil, mainAxisSize: MainAxisSize = .max, children: [any Widget] = []) {
        self.key = key
        self.mainAxisSize = mainAxisSize
        self.children = children
    }

    /// Creates a column whose children come from a result-builder block.
    public init(key: Key? = nil, mainAxisSize: MainAxisSize = .max, @WidgetBuilder content: () -> [any Widget]) {
        self.key = key
        self.mainAxisSize = mainAxisSize
        self.children = content()
    }

    /// Creates a vertical `RenderFlex`.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderFlex(direction: .vertical, mainAxisSize: mainAxisSize)
    }

    /// Keeps the axis vertical on an existing `RenderFlex`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let flex = renderObject as? RenderFlex else { return }
        flex.direction = .vertical
        flex.mainAxisSize = mainAxisSize
    }
}
