import AdigaFoundation

/// Shows slivers along the vertical axis and scrolls them with `controller` (Flutter's Viewport, vertical subset).
///
/// The children are slivers (`SliverList`, `SliverGrid`, `SliverToBoxAdapter`, `SliverPadding`). Creating or updating
/// the viewport attaches the controller, so the controller's offset and range follow the render object.
public struct Viewport: MultiChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The controller that scrolls this viewport. Optional: without one the viewport stays at offset zero.
    public var controller: ScrollController?
    /// The slivers, top to bottom.
    public var children: [any Widget]

    /// Creates a viewport.
    public init(key: Key? = nil, controller: ScrollController? = nil, children: [any Widget] = []) {
        self.key = key
        self.controller = controller
        self.children = children
    }

    /// Creates a `RenderViewport` at the controller's offset and attaches the controller to it.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        let viewport = RenderViewport(scrollOffset: controller?.offset ?? 0)
        controller?.attach(viewport)
        return viewport
    }

    /// Re-attaches the controller, which also gives the viewport the current offset.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let viewport = renderObject as? RenderViewport, let controller else { return }
        controller.attach(viewport)
    }
}

/// A sliver of box children stacked top to bottom (Flutter's SliverList, with eager children).
public struct SliverList: MultiChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The box children, in order.
    public var children: [any Widget]

    /// Creates a sliver list.
    public init(key: Key? = nil, children: [any Widget] = []) {
        self.key = key
        self.children = children
    }

    /// Creates a `RenderSliverList`.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderSliverList()
    }

    /// Nothing to update: the list has no configuration beyond its children.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {}
}

/// A sliver of box children in a grid of equal cells (Flutter's SliverGrid, fixed count and row height).
public struct SliverGrid: MultiChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Number of columns. At least one.
    public var crossAxisCount: Int
    /// Height of each row, in logical points.
    public var mainAxisExtent: Double
    /// The box children, filled row by row.
    public var children: [any Widget]

    /// Creates a sliver grid.
    public init(key: Key? = nil, crossAxisCount: Int, mainAxisExtent: Double, children: [any Widget] = []) {
        self.key = key
        self.crossAxisCount = crossAxisCount
        self.mainAxisExtent = mainAxisExtent
        self.children = children
    }

    /// Creates a `RenderSliverGrid` with these dimensions.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderSliverGrid(crossAxisCount: crossAxisCount, mainAxisExtent: mainAxisExtent)
    }

    /// Updates the column count and row height on an existing grid.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let grid = renderObject as? RenderSliverGrid else { return }
        grid.crossAxisCount = crossAxisCount
        grid.mainAxisExtent = mainAxisExtent
    }
}

/// A sliver that holds one box, so an ordinary widget can sit between other slivers (Flutter's SliverToBoxAdapter).
public struct SliverToBoxAdapter: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The box child.
    public var child: (any Widget)?

    /// Creates an adapter.
    public init(key: Key? = nil, child: (any Widget)? = nil) {
        self.key = key
        self.child = child
    }

    /// Creates a `RenderSliverToBoxAdapter`.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderSliverToBoxAdapter()
    }

    /// Nothing to update: the child is reconciled by the element.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {}
}

/// Adds space around one sliver (Flutter's SliverPadding). The top and bottom insets scroll with the content.
public struct SliverPadding: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The space around the child, in logical points.
    public var padding: EdgeInsets
    /// The sliver child.
    public var child: (any Widget)?

    /// Creates a sliver padding.
    public init(key: Key? = nil, padding: EdgeInsets, child: (any Widget)? = nil) {
        self.key = key
        self.padding = padding
        self.child = child
    }

    /// Creates a `RenderSliverPadding` with these insets.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderSliverPadding(padding: padding)
    }

    /// Updates the insets on an existing padding sliver.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        (renderObject as? RenderSliverPadding)?.padding = padding
    }
}
