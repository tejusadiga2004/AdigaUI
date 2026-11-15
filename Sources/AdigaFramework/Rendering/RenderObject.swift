import AdigaFoundation
import AdigaGraphics

/// Data a parent stores on each child (Flutter's ParentData). Subclasses add fields.
open class ParentData {
    public init() {}
}

/// Base of the render tree: layout, paint and hit testing for one node.
///
/// Parents own their children strongly; children hold `parent` weakly. A subclass adopts children with
/// `adoptChild(_:)`, releases them with `dropChild(_:)`, and reports them through `visitChildren(_:)`.
///
/// Dirty tracking:
/// - `markNeedsLayout()` dirties this node and its ancestors up to the nearest relayout boundary, and
///   schedules that boundary on the `PipelineOwner`.
/// - `markNeedsPaint()` dirties this node and all ancestors, and schedules the nearest repaint boundary.
///
/// Not yet: compositing bits, semantics, layer trees, intrinsic sizes, baselines.
open class RenderObject {
    /// The parent in the render tree, or nil for a root or a detached node.
    public weak var parent: RenderObject?

    /// Data the parent keeps for this child, such as its offset. Set by the parent in `setupParentData(_:)`.
    public var parentData: ParentData?

    /// The owner this node is attached to, or nil while detached.
    public private(set) weak var owner: PipelineOwner?

    /// True while this node must be laid out again. Cleared by layout.
    public internal(set) var needsLayout = true

    /// True while this node or a descendant must be painted again. Cleared by painting.
    public internal(set) var needsPaint = true

    /// Set by layout. True when this node lays itself out independently of its parent.
    var isRelayoutBoundary = false

    /// The picture recorded for a repaint boundary, reused until the boundary is dirtied.
    public private(set) var cachedPicture: Picture?

    /// Creates a node with no parent and no children.
    public init() {}

    /// Whether this node records its own picture and reuses it while clean. The root is always a boundary.
    open var isRepaintBoundary: Bool { false }

    /// Sizes this object within `constraints` and lays out its children. Subclasses override this.
    /// Not yet: separate `performResize`; the result is clamped to `constraints` by the caller.
    open func performLayout(constraints: BoxConstraints) -> Size {
        constraints.smallest
    }

    /// Paints this object and its children into `canvas`. `offset` is where this object's origin lands
    /// in the canvas. Containers paint children through `paintNode(into:offset:)`.
    open func paint(into canvas: inout Canvas, offset: Offset) {}

    /// Whether `position` (in this object's local coordinates) hits this object or a child.
    /// Use `hitTest(_:position:)` with a `HitTestResult` to learn which object was hit.
    open func hitTest(_ position: Offset) -> Bool {
        var result = HitTestResult()
        return hitTest(&result, position: position)
    }

    /// Adds every hit object to `result`, topmost first, and returns whether anything was hit.
    /// The default checks children only. Boxes also check their own bounds.
    open func hitTest(_ result: inout HitTestResult, position: Offset) -> Bool {
        hitTestChildren(&result, position: position)
    }

    /// Hit tests children in reverse paint order. Containers override this.
    open func hitTestChildren(_ result: inout HitTestResult, position: Offset) -> Bool {
        false
    }

    /// Children managed through `insertChild`, `removeChild` and `moveChild`, in paint order.
    /// Subclasses with their own child storage (RenderProxyBox, RenderFlex) leave this empty and override the methods.
    public private(set) var renderChildren: [RenderObject] = []

    /// Calls `visitor` for each child, in paint order. Containers override this.
    /// The default visits `renderChildren`.
    open func visitChildren(_ visitor: (RenderObject) -> Void) {
        for child in renderChildren {
            visitor(child)
        }
    }

    /// Inserts `child` into `renderChildren` at `index` (clamped to 0...count) and adopts it.
    /// If `child` is already a child of this node, this is `moveChild(_:to:)`. If it belongs to another parent,
    /// it is removed from that parent first.
    open func insertChild(_ child: RenderObject, at index: Int) {
        if renderChildren.contains(where: { $0 === child }) {
            moveChild(child, to: index)
            return
        }
        if let previous = child.parent {
            previous.removeChild(child)
        }
        renderChildren.insert(child, at: Swift.min(Swift.max(index, 0), renderChildren.count))
        adoptChild(child)
    }

    /// Removes `child` from `renderChildren` and drops it. Does nothing when `child` is not a child of this node.
    open func removeChild(_ child: RenderObject) {
        guard let index = renderChildren.firstIndex(where: { $0 === child }) else { return }
        renderChildren.remove(at: index)
        dropChild(child)
    }

    /// Moves an existing child to `index`, the position in the final list (clamped to 0...count).
    /// Does nothing when `child` is not a child of this node. Marks this node dirty for layout and paint.
    open func moveChild(_ child: RenderObject, to index: Int) {
        guard let current = renderChildren.firstIndex(where: { $0 === child }) else { return }
        renderChildren.remove(at: current)
        renderChildren.insert(child, at: Swift.min(Swift.max(index, 0), renderChildren.count))
        markNeedsLayout()
        markNeedsPaint()
    }

    /// Makes the children exactly `ordered`, in that order. An object that is not a child yet is inserted at its
    /// position, and a child missing from `ordered` is removed. `ordered` must not repeat an object.
    /// This default uses `insertChild`, `moveChild` and `removeChild`, so each move costs O(n). A container with its
    /// own storage overrides it to reorder in one pass, and must keep this postcondition.
    open func reorderChildren(_ ordered: [RenderObject]) {
        let wanted = Set(ordered.map { ObjectIdentifier($0) })
        precondition(wanted.count == ordered.count, "reorderChildren received the same child twice")
        var current: [RenderObject] = []
        visitChildren { current.append($0) }
        for (index, object) in ordered.enumerated() {
            if index < current.count, current[index] === object {
                continue
            }
            if let from = current.firstIndex(where: { $0 === object }) {
                current.remove(at: from)
                moveChild(object, to: index)
            } else {
                insertChild(object, at: index)
            }
            current.insert(object, at: Swift.min(index, current.count))
        }
        for object in current where !wanted.contains(ObjectIdentifier(object)) {
            removeChild(object)
        }
    }

    /// Lets the parent set up `child.parentData` before adoption. Containers override this.
    open func setupParentData(_ child: RenderObject) {}

    /// Lays out this node on its own, with the constraints from its last layout. Called by the owner
    /// for relayout boundaries. Boxes override this.
    func relayoutBoundary() {
        needsLayout = false
    }

    /// Takes `child` into this node. Marks this node dirty for layout.
    public final func adoptChild(_ child: RenderObject) {
        setupParentData(child)
        child.parent = self
        child.isRelayoutBoundary = false
        child.needsLayout = true
        child.needsPaint = true
        if let owner {
            child.attach(to: owner)
        }
        markNeedsLayout()
        markNeedsPaint()
    }

    /// Releases `child` from this node and detaches it from the owner.
    public final func dropChild(_ child: RenderObject) {
        child.parent = nil
        child.detach()
        markNeedsLayout()
        markNeedsPaint()
    }

    /// Marks this node as needing layout. The request goes to the nearest relayout boundary.
    public final func markNeedsLayout() {
        if needsLayout { return }
        needsLayout = true
        if let parent, !isRelayoutBoundary {
            parent.markNeedsLayout()
        } else {
            owner?.scheduleLayout(self)
        }
    }

    /// Marks this node as needing paint. Ancestors are marked too, so cached boundary pictures are rebuilt.
    public final func markNeedsPaint() {
        if needsPaint { return }
        needsPaint = true
        if isPaintRoot {
            owner?.scheduleRepaint(self)
        }
        parent?.markNeedsPaint()
    }

    /// Paints this node at `offset` in `canvas`. A repaint boundary records its picture once and
    /// replays it while it is clean; any other node paints directly.
    public final func paintNode(into canvas: inout Canvas, offset: Offset) {
        guard isPaintRoot else {
            needsPaint = false
            paint(into: &canvas, offset: offset)
            return
        }
        if needsPaint || cachedPicture == nil {
            recordPicture()
        }
        guard let picture = cachedPicture else { return }
        if offset == .zero {
            canvas.draw(picture)
        } else {
            canvas.save()
            canvas.translate(offset)
            canvas.draw(picture)
            canvas.restore()
        }
    }

    /// Number of ancestors. Used by the owner to order layout (shallow first) and paint (deep first).
    var depth: Int {
        var count = 0
        var node = parent
        while let current = node {
            count += 1
            node = current.parent
        }
        return count
    }

    /// True when this node is a relayout boundary or has no parent. Owners schedule these.
    var isLayoutRoot: Bool { isRelayoutBoundary || parent == nil }

    /// True when this node is a repaint boundary or has no parent. Owners schedule these.
    var isPaintRoot: Bool { isRepaintBoundary || parent == nil }

    /// Records the picture of a dirty repaint boundary. Called by the owner's paint flush.
    func recordIfNeeded() {
        if needsPaint && isPaintRoot {
            recordPicture()
        }
    }

    private func recordPicture() {
        var recorder = Canvas()
        needsPaint = false
        paint(into: &recorder, offset: .zero)
        cachedPicture = recorder.finish()
    }

    func attach(to owner: PipelineOwner) {
        self.owner = owner
        if needsLayout && isLayoutRoot {
            owner.scheduleLayout(self)
        }
        if needsPaint && isPaintRoot {
            owner.scheduleRepaint(self)
        }
        visitChildren { child in
            child.attach(to: owner)
        }
    }

    func detach() {
        owner = nil
        visitChildren { child in
            child.detach()
        }
    }
}
