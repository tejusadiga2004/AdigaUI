import AdigaFoundation

/// A scrollable area: slivers in a viewport, a scrollbar on its right edge, and wheel or trackpad scrolling
/// (Flutter's CustomScrollView with a scrollbar). Scrolling moves `controller`.
///
/// Wheel, trackpad and vertical drag deltas are applied as `-dy`, so a scroll toward the bottom moves the content up.
/// The sign is set by hand; check it on screen against the platform's natural-scrolling setting.
public struct ScrollView: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The controller that owns the scroll offset.
    public var controller: ScrollController
    /// Whether to show a vertical scrollbar on the right edge.
    public var showsScrollbar: Bool
    /// The slivers, top to bottom.
    public var slivers: [any Widget]

    /// Creates a scroll view over `slivers`.
    public init(
        key: Key? = nil,
        controller: ScrollController,
        showsScrollbar: Bool = true,
        slivers: [any Widget] = []
    ) {
        self.key = key
        self.controller = controller
        self.showsScrollbar = showsScrollbar
        self.slivers = slivers
    }

    /// Builds the viewport, the optional scrollbar, and a listener that turns scroll events into offset changes.
    public func build(context: any BuildContext) -> any Widget {
        let controller = controller
        var stackChildren: [any Widget] = [Viewport(controller: controller, children: slivers)]
        if showsScrollbar {
            stackChildren.append(
                Positioned(top: 0, right: 0, bottom: 0, width: 8, child: Scrollbar(controller: controller)))
        }
        return Listener(
            onScroll: { delta in controller.scrollBy(-delta.dy) },
            onVerticalDragUpdate: { dy in controller.scrollBy(-dy) },
            child: Stack(children: stackChildren))
    }
}

/// A scrollable vertical list of box children (Flutter's ListView, with eager children).
public struct ListView: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The controller that owns the scroll offset.
    public var controller: ScrollController
    /// The rows, top to bottom.
    public var children: [any Widget]

    /// Creates a list over `children`.
    public init(key: Key? = nil, controller: ScrollController, children: [any Widget] = []) {
        self.key = key
        self.controller = controller
        self.children = children
    }

    /// A list that builds only the rows near the visible area (Flutter's ListView.builder with a fixed item extent).
    /// Pass a `KeepAliveCache` to keep rows' state when they scroll out and back.
    public static func builder(
        key: Key? = nil,
        controller: ScrollController,
        itemExtent: Double,
        itemCount: Int,
        keepAlive: KeepAliveCache? = nil,
        itemBuilder: @escaping @MainActor (Int) -> any Widget
    ) -> LazyListView {
        LazyListView(
            key: key,
            controller: controller,
            itemExtent: itemExtent,
            delegate: SliverChildBuilderDelegate(childCount: itemCount, builder: itemBuilder),
            keepAlive: keepAlive)
    }

    /// Wraps the rows in a sliver list inside a scroll view.
    public func build(context: any BuildContext) -> any Widget {
        let rows: [any Widget] = [SliverList(children: children)]
        return ScrollView(key: nil, controller: controller, slivers: rows)
    }
}

/// A scrollable grid of equal cells (Flutter's GridView with a fixed column count and row height).
public struct GridView: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The controller that owns the scroll offset.
    public var controller: ScrollController
    /// Number of columns. At least one.
    public var crossAxisCount: Int
    /// Height of each row, in logical points.
    public var mainAxisExtent: Double
    /// The cells, filled row by row.
    public var children: [any Widget]

    /// Creates a grid over `children`.
    public init(
        key: Key? = nil,
        controller: ScrollController,
        crossAxisCount: Int,
        mainAxisExtent: Double,
        children: [any Widget] = []
    ) {
        self.key = key
        self.controller = controller
        self.crossAxisCount = crossAxisCount
        self.mainAxisExtent = mainAxisExtent
        self.children = children
    }

    /// Wraps the cells in a sliver grid inside a scroll view.
    public func build(context: any BuildContext) -> any Widget {
        let slivers: [any Widget] = [
            SliverGrid(crossAxisCount: crossAxisCount, mainAxisExtent: mainAxisExtent, children: children)
        ]
        return ScrollView(controller: controller, slivers: slivers)
    }
}

/// A scroll view whose contents are slivers the caller chooses (Flutter's CustomScrollView).
public struct CustomScrollView: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The controller that owns the scroll offset.
    public var controller: ScrollController
    /// The slivers, top to bottom.
    public var slivers: [any Widget]

    /// Creates a custom scroll view over `slivers`.
    public init(key: Key? = nil, controller: ScrollController, slivers: [any Widget] = []) {
        self.key = key
        self.controller = controller
        self.slivers = slivers
    }

    /// Wraps the slivers in a scroll view.
    public func build(context: any BuildContext) -> any Widget {
        ScrollView(controller: controller, slivers: slivers)
    }
}
