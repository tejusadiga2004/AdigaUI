import AdigaFoundation
import AdigaGraphics

/// Parent data for children of box containers: the child's offset within the parent.
open class BoxParentData: ParentData {
    /// Where the child's origin sits in the parent's coordinates.
    public var offset: Offset = .zero
}

/// A render object with a rectangular `size` laid out by constraints (Flutter's RenderBox).
///
/// Subclasses implement `performLayout(constraints:)`, call `layout(_:parentUsesSize:)` on each child, and
/// set child offsets with `setBoxOffset(_:for:)`.
///
/// Not yet: `performResize` split (`sizedByParent` only changes the boundary decision), intrinsic sizes,
/// baselines, dry layout.
open class RenderBox: RenderObject {
    /// The size chosen by the last layout.
    public private(set) var size: Size = .zero

    /// The constraints passed to the last layout, or nil before the first layout.
    public private(set) var constraints: BoxConstraints?

    /// True when the size depends only on the constraints, not on children. Makes the box a relayout boundary.
    open var sizedByParent: Bool { false }

    /// Creates a box with size zero and no constraints.
    public override init() {
        super.init()
    }

    /// Lays out this box under `constraints`. Does nothing when the box is clean and the constraints are unchanged.
    ///
    /// Pass `parentUsesSize: true` when the parent reads `size`. The box then becomes a relayout boundary only
    /// when its constraints are tight, or when it has no parent. Pass `false` when the parent ignores the size.
    public final func layout(_ constraints: BoxConstraints, parentUsesSize: Bool = false) {
        isRelayoutBoundary = !parentUsesSize || sizedByParent || constraints.isTight || parent == nil
        if !needsLayout && self.constraints == constraints {
            return
        }
        self.constraints = constraints
        needsLayout = false
        size = constraints.constrain(performLayout(constraints: constraints))
        markNeedsPaint()
    }

    /// Re-runs layout for this boundary with its last constraints. Called by the owner.
    override func relayoutBoundary() {
        guard let last = constraints else { return }
        layout(last)
    }

    /// The offset a parent stored for `child`, or zero when none.
    public final func boxOffset(of child: RenderObject) -> Offset {
        (child.parentData as? BoxParentData)?.offset ?? .zero
    }

    /// Stores `offset` for `child`. Box containers call this from `performLayout`.
    public final func setBoxOffset(_ offset: Offset, for child: RenderObject) {
        (child.parentData as? BoxParentData)?.offset = offset
    }

    /// Gives box children a `BoxParentData` before they are adopted.
    open override func setupParentData(_ child: RenderObject) {
        if !(child.parentData is BoxParentData) {
            child.parentData = BoxParentData()
        }
    }

    /// Whether this box itself is hit at `position`, beyond its children. False by default.
    open func hitTestSelf(_ position: Offset) -> Bool {
        false
    }

    /// Hits this box when `position` is inside its size and a child or `hitTestSelf` accepts it.
    open override func hitTest(_ result: inout HitTestResult, position: Offset) -> Bool {
        guard Rect.fromOriginSize(.zero, size).contains(position) else {
            return false
        }
        if hitTestChildren(&result, position: position) || hitTestSelf(position) {
            result.add(HitTestEntry(target: self, localPosition: position))
            return true
        }
        return false
    }
}
