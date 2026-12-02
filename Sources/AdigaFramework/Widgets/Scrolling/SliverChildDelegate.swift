import AdigaFoundation

/// Supplies the children of a lazy list on demand (Flutter's SliverChildDelegate, fixed-extent subset).
@MainActor
public protocol SliverChildDelegate {
    /// How many children the list has.
    var childCount: Int { get }
    /// The widget for the child at `index`. Called only for children near the visible area.
    func child(at index: Int) -> any Widget
    /// The key that identifies the child at `index`, or nil to identify it by its index. A keyed child keeps its state
    /// when its position changes, so a row follows its item through insertions and reordering (Flutter's
    /// findChildIndexCallback).
    func key(at index: Int) -> Key?
}

extension SliverChildDelegate {
    /// By default children are identified by their index.
    public func key(at index: Int) -> Key? {
        nil
    }
}

/// A delegate that builds each child with a closure. `keyForIndex` names the item at each index, so a row keeps its state
/// when its item moves (see `SliverChildDelegate.key(at:)`).
public struct SliverChildBuilderDelegate: SliverChildDelegate {
    /// How many children the list has.
    public let childCount: Int
    /// Builds the child at an index.
    public let builder: @MainActor (Int) -> any Widget
    /// The key of the item at an index, or nil to identify rows by index.
    public let keyForIndex: (@MainActor (Int) -> Key?)?

    /// Creates a delegate with `childCount` children built by `builder`.
    public init(
        childCount: Int,
        keyForIndex: (@MainActor (Int) -> Key?)? = nil,
        builder: @escaping @MainActor (Int) -> any Widget
    ) {
        self.childCount = childCount
        self.keyForIndex = keyForIndex
        self.builder = builder
    }

    /// Calls the builder for `index`.
    public func child(at index: Int) -> any Widget {
        builder(index)
    }

    /// The key of the item at `index`, from `keyForIndex`.
    public func key(at index: Int) -> Key? {
        keyForIndex?(index)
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
/// By default a row that leaves the window loses its state. Pass a `KeepAliveCache` to keep up to its capacity of
/// rows alive, so they keep their state when they scroll back (E14-S3-T2). Opt-in: the default keeps nothing.
public struct LazyListView: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The controller that owns the scroll offset.
    public var controller: ScrollController
    /// Height of each row, in logical points.
    public var itemExtent: Double
    /// Supplies the rows.
    public var delegate: any SliverChildDelegate
    /// Keeps the state of rows that leave the window, or nil to drop them.
    public var keepAlive: KeepAliveCache?
    /// How far beyond the visible area rows are built, in logical points, or nil for one row on each side.
    public var cacheExtent: Double?

    /// Creates a lazy list.
    public init(
        key: Key? = nil,
        controller: ScrollController,
        itemExtent: Double,
        delegate: any SliverChildDelegate,
        keepAlive: KeepAliveCache? = nil,
        cacheExtent: Double? = nil
    ) {
        self.key = key
        self.controller = controller
        self.itemExtent = itemExtent
        self.delegate = delegate
        self.keepAlive = keepAlive
        self.cacheExtent = cacheExtent
    }

    /// Rebuilds the visible window whenever the scroll position changes.
    public func build(context: any BuildContext) -> any Widget {
        let controller = controller
        let itemExtent = itemExtent
        let delegate = delegate
        let keepAlive = keepAlive
        let cacheItems = cacheExtent.map { Swift.max(0, Int(($0 / itemExtent).rounded(.up))) } ?? 1
        let owner = (context as? Element)?.owner
        return ListenableBuilder(listenable: controller.position) { _ in
            let count = delegate.childCount
            let range = SliverChildRange.visible(
                scrollOffset: controller.offset,
                viewportExtent: controller.viewportExtent,
                itemExtent: itemExtent,
                itemCount: count,
                cacheItems: cacheItems)
            if let keepAlive, let owner {
                keepAlive.update(
                    scrollOffset: controller.offset, viewportExtent: controller.viewportExtent,
                    itemExtent: itemExtent, itemCount: count, owner: owner)
            }
            var slivers: [any Widget] = []
            if range.lowerBound > 0 {
                slivers.append(SliverToBoxAdapter(child: SizedBox(height: Double(range.lowerBound) * itemExtent)))
            }
            let rows: [any Widget] = range.map { index in
                SizedBox(
                    key: delegate.key(at: index) ?? keepAlive?.key(for: index) ?? .value(index), height: itemExtent,
                    child: delegate.child(at: index))
            }
            slivers.append(SliverList(children: rows))
            let after = count - range.upperBound
            if after > 0 {
                slivers.append(SliverToBoxAdapter(child: SizedBox(height: Double(after) * itemExtent)))
            }
            return ScrollView(controller: controller, slivers: slivers)
        }
    }

    /// Releases the rows this list kept alive, so their elements are unmounted with the list.
    public func dispose(context: any BuildContext) {
        guard let keepAlive, let owner = (context as? Element)?.owner else { return }
        keepAlive.releaseAll(owner: owner)
    }
}

/// Keeps the state of a lazy list's rows alive after they scroll out of the window (E14-S3-T2). Opt-in: pass one to
/// `ListView.builder(keepAlive:)`. The cache holds up to `capacity` rows; when a row is pushed out, its state is
/// released and the row is rebuilt from scratch if it returns.
///
/// Create one per list and keep it for the list's lifetime, as with `ScrollController`. Rows keep their state
/// only while they are in the cache. Not yet: keeping rows across a change to the list's delegate.
@MainActor
public final class KeepAliveCache {
    /// The most rows kept alive at once, outside the window.
    public let capacity: Int
    /// The global key of each row, created on first use and stable after that.
    private var rowKeys: [Int: Key] = [:]
    /// The scroll offset at the last build. The rows before this build are the window at this offset, which is
    /// worked out again once the viewport has a size.
    private var lastOffset: Double?

    /// Creates a cache that keeps up to `capacity` rows alive. A capacity of zero keeps nothing.
    public init(capacity: Int) {
        self.capacity = Swift.max(capacity, 0)
    }

    /// The global key for the row at `index`.
    func key(for index: Int) -> Key {
        if let key = rowKeys[index] {
            return key
        }
        let key = Key.global()
        rowKeys[index] = key
        return key
    }

    /// Moves the rows that left the window since the last build into the kept set, and takes back the rows that came
    /// into it. Before the viewport has a size the window is a guess, so only the offset is recorded.
    func update(
        scrollOffset: Double, viewportExtent: Double, itemExtent: Double, itemCount: Int, owner: BuildOwner
    ) {
        defer { lastOffset = scrollOffset }
        guard capacity > 0, viewportExtent > 0 else { return }
        let window = { (offset: Double) in
            SliverChildRange.visible(
                scrollOffset: offset, viewportExtent: viewportExtent, itemExtent: itemExtent, itemCount: itemCount)
        }
        let newWindow = window(scrollOffset)
        let oldWindow = lastOffset.map(window) ?? 0..<0
        // Take back rows that re-enter first, so the cap only evicts rows that are actually leaving.
        for index in newWindow {
            owner.unkeep(key(for: index))
        }
        for index in oldWindow where !newWindow.contains(index) {
            owner.keep(key(for: index), capacity: capacity)
        }
    }

    /// Releases every row this cache has keyed.
    func releaseAll(owner: BuildOwner) {
        for key in rowKeys.values {
            owner.releaseKept(key)
        }
        rowKeys.removeAll()
        lastOffset = nil
    }
}
