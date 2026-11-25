import AdigaFoundation

/// Supplies the children of a lazy list on demand (Flutter's SliverChildDelegate, fixed-extent subset).
@MainActor
public protocol SliverChildDelegate {
    /// How many children the list has.
    var childCount: Int { get }
    /// The widget for the child at `index`. Called only for children near the visible area.
    func child(at index: Int) -> any Widget
}

/// A delegate that builds each child with a closure.
public struct SliverChildBuilderDelegate: SliverChildDelegate {
    /// How many children the list has.
    public let childCount: Int
    /// Builds the child at an index.
    public let builder: @MainActor (Int) -> any Widget

    /// Creates a delegate with `childCount` children built by `builder`.
    public init(childCount: Int, builder: @escaping @MainActor (Int) -> any Widget) {
        self.childCount = childCount
        self.builder = builder
    }

    /// Calls the builder for `index`.
    public func child(at index: Int) -> any Widget {
        builder(index)
    }
}

/// Works out which children of a fixed-extent list are near the visible area (pure arithmetic).
public enum SliverChildRange {
    /// The indices to build: the rows that overlap the viewport, plus `cacheItems` rows on each side.
    ///
    /// Before the viewport has been laid out (`viewportExtent` is zero), it assumes `fallbackItems` rows fit, so the
    /// first frame still shows something.
    public static func visible(
        scrollOffset: Double,
        viewportExtent: Double,
        itemExtent: Double,
        itemCount: Int,
        cacheItems: Int = 1,
        fallbackItems: Int = 50
    ) -> Range<Int> {
        guard itemCount > 0, itemExtent > 0 else { return 0..<0 }
        let window = viewportExtent > 0 ? viewportExtent : Double(fallbackItems) * itemExtent
        let top = Swift.max(scrollOffset, 0)
        // Clamp before converting to Int, so a huge offset cannot overflow.
        let first = Int(Swift.min(top / itemExtent, Double(itemCount)))
        let last = Int(Swift.min((top + window) / itemExtent, Double(itemCount)))
        let lower = Swift.max(0, first - cacheItems)
        let upper = Swift.min(itemCount, last + 1 + cacheItems)
        return lower < upper ? lower..<upper : 0..<0
    }
}

/// A fixed-extent list that builds only the rows near the visible area (Flutter's ListView.builder, the
/// fixed-extent subset). It rebuilds when the scroll position changes.
///
/// Rows are `itemExtent` tall. Rows outside the window are replaced by spacers, so the scroll range stays correct.
/// A row that leaves the window loses its state; keep-alive is not supported yet (E14-S3-T2).
public struct LazyListView: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The controller that owns the scroll offset.
    public var controller: ScrollController
    /// Height of each row, in logical points.
    public var itemExtent: Double
    /// Supplies the rows.
    public var delegate: any SliverChildDelegate

    /// Creates a lazy list.
    public init(
        key: Key? = nil,
        controller: ScrollController,
        itemExtent: Double,
        delegate: any SliverChildDelegate
    ) {
        self.key = key
        self.controller = controller
        self.itemExtent = itemExtent
        self.delegate = delegate
    }

    /// Rebuilds the visible window whenever the scroll position changes.
    public func build(context: any BuildContext) -> any Widget {
        let controller = controller
        let itemExtent = itemExtent
        let delegate = delegate
        return ListenableBuilder(listenable: controller.position) { _ in
            let count = delegate.childCount
            let range = SliverChildRange.visible(
                scrollOffset: controller.offset,
                viewportExtent: controller.viewportExtent,
                itemExtent: itemExtent,
                itemCount: count)
            var slivers: [any Widget] = []
            if range.lowerBound > 0 {
                slivers.append(SliverToBoxAdapter(child: SizedBox(height: Double(range.lowerBound) * itemExtent)))
            }
            let rows: [any Widget] = range.map { index in
                SizedBox(key: .value(index), height: itemExtent, child: delegate.child(at: index))
            }
            slivers.append(SliverList(children: rows))
            let after = count - range.upperBound
            if after > 0 {
                slivers.append(SliverToBoxAdapter(child: SizedBox(height: Double(after) * itemExtent)))
            }
            return ScrollView(controller: controller, slivers: slivers)
        }
    }
}
