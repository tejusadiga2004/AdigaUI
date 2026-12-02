import AdigaFoundation

/// A scrollable area: slivers in a viewport, a scrollbar on its right edge, and wheel or trackpad scrolling
/// (Flutter's CustomScrollView with a scrollbar). Scrolling moves `controller`.
///
/// Vertically, wheel, trackpad and vertical drag deltas are applied as `-dy`, so a scroll toward the bottom moves the
/// content up. The sign is set by hand; check it on screen against the platform's natural-scrolling setting.
/// Horizontally, the horizontal delta `dx` and horizontal drags are applied as `-dx`, and a wheel that reports only `dy`
/// scrolls the list too. A horizontal view has a scrollbar along its bottom edge, which can be dragged.
public struct ScrollView: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The controller that owns the scroll offset.
    public var controller: ScrollController
    /// The axis the slivers scroll along.
    public var scrollDirection: Axis
    /// Whether the content starts at the far end of the view (bottom or right) and grows back toward it.
    public var reverse: Bool
    /// How far beyond the visible area slivers are laid out and kept, in logical points.
    public var cacheExtent: Double
    /// Whether to show a scrollbar: on the right edge when vertical, along the bottom when horizontal.
    public var showsScrollbar: Bool
    /// The slivers, top to bottom (or left to right when horizontal).
    public var slivers: [any Widget]

    /// Creates a scroll view over `slivers`.
    public init(
        key: Key? = nil,
        controller: ScrollController,
        scrollDirection: Axis = .vertical,
        reverse: Bool = false,
        cacheExtent: Double = 0,
        showsScrollbar: Bool = true,
        slivers: [any Widget] = []
    ) {
        self.key = key
        self.controller = controller
        self.scrollDirection = scrollDirection
        self.reverse = reverse
        self.cacheExtent = cacheExtent
        self.showsScrollbar = showsScrollbar
        self.slivers = slivers
    }

    /// Builds the viewport, the optional scrollbar, and a listener that turns scroll events into offset changes.
    public func build(context: any BuildContext) -> any Widget {
        let controller = controller
        let horizontal = scrollDirection == .horizontal
        var stackChildren: [any Widget] = [
            Viewport(
                controller: controller, scrollDirection: scrollDirection, reverse: reverse,
                cacheExtent: cacheExtent, children: slivers)
        ]
        if showsScrollbar {
            // Dragging the bar moves the content so the thumb follows the pointer. The track length comes from the bar's
            // own layout, so the drag ratio is right at any window size.
            let bar: any Widget = horizontal ? horizontalBar(controller) : verticalBar(controller)
            stackChildren.append(
                Positioned(
                    left: horizontal ? 0 : nil, top: horizontal ? nil : 0, right: 0, bottom: 0,
                    width: horizontal ? nil : 8, height: horizontal ? 8 : nil, child: bar))
        }
        if horizontal {
            return Listener(
                onScroll: { delta in controller.scrollBy(-(delta.dx != 0 ? delta.dx : delta.dy)) },
                onHorizontalDragUpdate: { dx in controller.scrollBy(-dx) },
                child: Stack(children: stackChildren))
        }
        return Listener(
            onScroll: { delta in controller.scrollBy(-delta.dy) },
            onVerticalDragUpdate: { dy in controller.scrollBy(-dy) },
            child: Stack(children: stackChildren))
    }
    /// The vertical bar: a drag on it scrolls by the thumb's share of the track.
    @MainActor
    private func verticalBar(_ controller: ScrollController) -> any Widget {
        LayoutBuilder { _, constraints in
            GestureDetector(
                onVerticalDragUpdate: { dy in
                    controller.scrollBy(
                        ScrollbarGeometry.contentDelta(
                            forThumbDelta: dy, trackLength: constraints.maxHeight,
                            viewportExtent: controller.viewportExtent, contentExtent: controller.contentExtent,
                            maxScrollExtent: controller.maxScrollExtent))
                },
                child: Scrollbar(controller: controller, axis: .vertical))
        }
    }

    /// The horizontal bar: a drag on it scrolls by the thumb's share of the track.
    @MainActor
    private func horizontalBar(_ controller: ScrollController) -> any Widget {
        LayoutBuilder { _, constraints in
            GestureDetector(
                onHorizontalDragUpdate: { dx in
                    controller.scrollBy(
                        ScrollbarGeometry.contentDelta(
                            forThumbDelta: dx, trackLength: constraints.maxWidth,
                            viewportExtent: controller.viewportExtent, contentExtent: controller.contentExtent,
                            maxScrollExtent: controller.maxScrollExtent))
                },
                child: Scrollbar(controller: controller, axis: .horizontal))
        }
    }
}

/// A scrollable list of box children, vertical by default (Flutter's ListView, with eager children).
public struct ListView: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The controller that owns the scroll offset.
    public var controller: ScrollController
    /// The axis the rows scroll along: rows stack top to bottom, or left to right when horizontal.
    public var scrollDirection: Axis
    /// The rows, top to bottom (or left to right when horizontal).
    public var children: [any Widget]

    /// Creates a list over `children`.
    public init(
        key: Key? = nil, controller: ScrollController, scrollDirection: Axis = .vertical, children: [any Widget] = []
    ) {
        self.key = key
        self.controller = controller
        self.scrollDirection = scrollDirection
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
        cacheExtent: Double? = nil,
        keyForIndex: (@MainActor (Int) -> Key?)? = nil,
        itemBuilder: @escaping @MainActor (Int) -> any Widget
    ) -> LazyListView {
        LazyListView(
            key: key,
            controller: controller,
            itemExtent: itemExtent,
            delegate: SliverChildBuilderDelegate(
                childCount: itemCount, keyForIndex: keyForIndex, builder: itemBuilder),
            keepAlive: keepAlive,
            cacheExtent: cacheExtent)
    }

    /// Wraps the rows in a sliver list inside a scroll view.
    public func build(context: any BuildContext) -> any Widget {
        let rows: [any Widget] = [SliverList(children: children)]
        return ScrollView(key: nil, controller: controller, scrollDirection: scrollDirection, slivers: rows)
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
    /// Space between columns, in logical points.
    public var crossAxisSpacing: Double
    /// Space between rows, in logical points.
    public var mainAxisSpacing: Double
    /// Width over height of each cell, or nil to use `mainAxisExtent`.
    public var childAspectRatio: Double?
    /// The height of each cell, by index, or nil to use `mainAxisExtent`.
    public var childHeights: [Double]?
    /// The cells, filled row by row.
    public var children: [any Widget]

    /// Creates a grid over `children`.
    public init(
        key: Key? = nil,
        controller: ScrollController,
        crossAxisCount: Int,
        mainAxisExtent: Double,
        crossAxisSpacing: Double = 0,
        mainAxisSpacing: Double = 0,
        childAspectRatio: Double? = nil,
        childHeights: [Double]? = nil,
        children: [any Widget] = []
    ) {
        self.key = key
        self.controller = controller
        self.crossAxisCount = crossAxisCount
        self.mainAxisExtent = mainAxisExtent
        self.crossAxisSpacing = crossAxisSpacing
        self.mainAxisSpacing = mainAxisSpacing
        self.childAspectRatio = childAspectRatio
        self.childHeights = childHeights
        self.children = children
    }

    /// Wraps the cells in a sliver grid inside a scroll view.
    public func build(context: any BuildContext) -> any Widget {
        let slivers: [any Widget] = [
            SliverGrid(
                crossAxisCount: crossAxisCount, mainAxisExtent: mainAxisExtent, crossAxisSpacing: crossAxisSpacing,
                mainAxisSpacing: mainAxisSpacing, childAspectRatio: childAspectRatio, childHeights: childHeights,
                children: children)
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
