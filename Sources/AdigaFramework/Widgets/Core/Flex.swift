import AdigaFoundation

/// Lays its children out along `direction` (Flutter's Flex).
///
/// Children are added through the render tree. The element layer does not yet call `RenderFlex.setChildren`,
/// so a mounted `Flex` has no render children. Not yet: flex factors (`Expanded`, `Flexible`), main and
/// cross alignment.
public struct Flex: MultiChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The main axis.
    public var direction: Axis
    /// The children, in order.
    public var children: [any Widget]

    /// Creates a flex widget.
    public init(key: Key? = nil, direction: Axis, children: [any Widget] = []) {
        self.key = key
        self.direction = direction
        self.children = children
    }

    /// Creates a `RenderFlex` along `direction`.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderFlex(direction: direction)
    }

    /// Sets the main axis on an existing `RenderFlex`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        (renderObject as? RenderFlex)?.direction = direction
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
    /// The children, in order from top to bottom.
    public var children: [any Widget]

    /// Creates a column widget.
    public init(key: Key? = nil, children: [any Widget] = []) {
        self.key = key
        self.children = children
    }

    /// Creates a vertical `RenderFlex`.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderFlex(direction: .vertical)
    }

    /// Keeps the axis vertical on an existing `RenderFlex`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        (renderObject as? RenderFlex)?.direction = .vertical
    }
}
