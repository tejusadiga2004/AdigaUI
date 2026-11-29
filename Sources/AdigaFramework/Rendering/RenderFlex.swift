import AdigaFoundation
import AdigaGraphics

/// The direction of a flex layout's main axis.
public enum Axis: Hashable, Sendable {
    /// Children are laid out left to right (Flutter's `Axis.horizontal`, a row).
    case horizontal
    /// Children are laid out top to bottom (Flutter's `Axis.vertical`, a column).
    case vertical
}

/// How much of the main axis a flex box takes (Flutter's MainAxisSize).
public enum MainAxisSize: Hashable, Sendable {
    /// Takes all the main-axis space it is offered (the default).
    case max
    /// Takes only as much main-axis space as its children use, so a card can be as tall as its content.
    case min
}

/// How a flex child fills its share of the main axis (Flutter's FlexFit).
public enum FlexFit: Hashable, Sendable {
    /// The child must fill its share exactly.
    case tight
    /// The child may be smaller than its share.
    case loose
}

/// Parent data for `RenderFlex` children: the flex factor and fit.
public final class FlexParentData: BoxParentData {
    /// Share of the free main-axis space. Zero means the child is not flexible.
    public var flex: Int = 0
    /// How the child uses its share.
    public var fit: FlexFit = .tight
}

/// Lays children out along one axis (a row or a column). Children with a flex factor share the space
/// that the other children leave. The cross axis is start-aligned and sized to the largest child.
///
/// Not yet: main and cross alignment, overflow reporting, and intrinsic sizes.
/// A flex child on an unbounded main axis is laid out as an inflexible child.
public final class RenderFlex: RenderBox {
    /// The main axis.
    public var direction: Axis {
        didSet {
            if oldValue != direction {
                markNeedsLayout()
            }
        }
    }

    /// Whether the box fills the main axis it is offered, or only takes what its children use.
    public var mainAxisSize: MainAxisSize {
        didSet {
            if oldValue != mainAxisSize {
                markNeedsLayout()
            }
        }
    }

    /// The children in paint order. Set them with `setChildren(_:)`.
    public private(set) var children: [RenderBox] = []

    /// Creates an empty flex box.
    public init(direction: Axis = .vertical, mainAxisSize: MainAxisSize = .max) {
        self.direction = direction
        self.mainAxisSize = mainAxisSize
        super.init()
    }

    /// Replaces the children. Drops the ones no longer present and adopts the new ones.
    public func setChildren(_ newChildren: [RenderBox]) {
        let newIDs = Set(newChildren.map { ObjectIdentifier($0) })
        let oldIDs = Set(children.map { ObjectIdentifier($0) })
        for old in children where !newIDs.contains(ObjectIdentifier(old)) {
            dropChild(old)
        }
        for child in newChildren where !oldIDs.contains(ObjectIdentifier(child)) {
            adoptChild(child)
        }
        children = newChildren
        markNeedsLayout()
    }

    /// Sets the flex factor and fit of `child`. A factor of zero makes the child inflexible.
    public func setFlex(_ flex: Int, fit: FlexFit = .tight, for child: RenderBox) {
        guard let data = child.parentData as? FlexParentData else { return }
        data.flex = flex
        data.fit = fit
        markNeedsLayout()
    }

    public override func setupParentData(_ child: RenderObject) {
        if !(child.parentData is FlexParentData) {
            child.parentData = FlexParentData()
        }
    }

    public override func visitChildren(_ visitor: (RenderObject) -> Void) {
        for child in children {
            visitor(child)
        }
    }

    /// Inserts `child` into `children` at `index` (clamped), adopting it. Moves it when it is already a child.
    public override func insertChild(_ child: RenderObject, at index: Int) {
        guard let box = child as? RenderBox else {
            preconditionFailure("RenderFlex accepts only RenderBox children, got \(type(of: child))")
        }
        if children.contains(where: { $0 === box }) {
            moveChild(box, to: index)
            return
        }
        if let previous = box.parent, previous !== self {
            previous.removeChild(box)
        }
        children.insert(box, at: Swift.min(Swift.max(index, 0), children.count))
        adoptChild(box)
        markNeedsLayout()
    }

    /// Removes `child` from `children` and drops it.
    public override func removeChild(_ child: RenderObject) {
        guard let index = children.firstIndex(where: { $0 === child }) else { return }
        children.remove(at: index)
        dropChild(child)
        markNeedsLayout()
    }

    /// Puts `children` in `ordered` order in one pass. Objects that are not children yet are adopted, and children
    /// missing from `ordered` are dropped. Costs O(n), unlike the per-child moves of the generic default.
    public override func reorderChildren(_ ordered: [RenderObject]) {
        var boxes: [RenderBox] = []
        boxes.reserveCapacity(ordered.count)
        for object in ordered {
            guard let box = object as? RenderBox else {
                preconditionFailure("RenderFlex accepts only RenderBox children, got \(type(of: object))")
            }
            boxes.append(box)
        }
        let wanted = Set(boxes.map { ObjectIdentifier($0) })
        precondition(wanted.count == boxes.count, "RenderFlex.reorderChildren received the same child twice")
        if boxes.count == children.count, zip(boxes, children).allSatisfy({ $0 === $1 }) {
            return
        }
        let current = Set(children.map { ObjectIdentifier($0) })
        for box in boxes where !current.contains(ObjectIdentifier(box)) {
            if let previous = box.parent, previous !== self {
                previous.removeChild(box)
            }
            adoptChild(box)
        }
        for old in children where !wanted.contains(ObjectIdentifier(old)) {
            dropChild(old)
        }
        children = boxes
        markNeedsLayout()
        markNeedsPaint()
    }

    /// Moves an existing child to `index` in `children` (clamped).
    public override func moveChild(_ child: RenderObject, to index: Int) {
        guard let current = children.firstIndex(where: { $0 === child }) else { return }
        let box = children.remove(at: current)
        children.insert(box, at: Swift.min(Swift.max(index, 0), children.count))
        markNeedsLayout()
        markNeedsPaint()
    }

    public override func hitTestChildren(_ result: inout HitTestResult, position: Offset) -> Bool {
        for child in children.reversed() {
            if child.hitTest(&result, position: position - boxOffset(of: child)) {
                return true
            }
        }
        return false
    }

    public override func paint(into canvas: inout Canvas, offset: Offset) {
        for child in children {
            child.paintNode(into: &canvas, offset: offset + boxOffset(of: child))
        }
    }

    /// Lays out inflexible children first, with the space they leave, then splits the rest by flex factor.
    public override func performLayout(constraints: BoxConstraints) -> Size {
        let horizontal = direction == .horizontal
        let maxMain = horizontal ? constraints.maxWidth : constraints.maxHeight
        let maxCross = horizontal ? constraints.maxHeight : constraints.maxWidth
        let boundedMain = maxMain.isFinite

        func mainExtent(_ size: Size) -> Double { horizontal ? size.width : size.height }
        func crossExtent(_ size: Size) -> Double { horizontal ? size.height : size.width }
        func childConstraints(mainMin: Double, mainMax: Double) -> BoxConstraints {
            horizontal
                ? BoxConstraints(minWidth: mainMin, maxWidth: mainMax, minHeight: 0, maxHeight: maxCross)
                : BoxConstraints(minWidth: 0, maxWidth: maxCross, minHeight: mainMin, maxHeight: mainMax)
        }

        var inflexibleMain = 0.0
        var maxChildCross = 0.0
        var flexibleChildren: [RenderBox] = []
        var totalFlex = 0

        for child in children {
            let flex = flexOf(child)
            if flex > 0 && boundedMain {
                flexibleChildren.append(child)
                totalFlex += flex
                continue
            }
            let remaining = Swift.max(0, maxMain - inflexibleMain)
            child.layout(childConstraints(mainMin: 0, mainMax: remaining), parentUsesSize: true)
            inflexibleMain += mainExtent(child.size)
            maxChildCross = Swift.max(maxChildCross, crossExtent(child.size))
        }

        let freeSpace = Swift.max(0, maxMain - inflexibleMain)
        for child in flexibleChildren {
            let share = freeSpace * Double(flexOf(child)) / Double(totalFlex)
            let fit = (child.parentData as? FlexParentData)?.fit ?? .tight
            let mainMin = fit == .tight ? share : 0
            child.layout(childConstraints(mainMin: mainMin, mainMax: share), parentUsesSize: true)
            maxChildCross = Swift.max(maxChildCross, crossExtent(child.size))
        }

        var position = 0.0
        for child in children {
            setBoxOffset(horizontal ? Offset(dx: position, dy: 0) : Offset(dx: 0, dy: position), for: child)
            position += mainExtent(child.size)
        }

        let mainSize = boundedMain && mainAxisSize == .max ? maxMain : position
        let size =
            horizontal
            ? Size(width: mainSize, height: maxChildCross)
            : Size(width: maxChildCross, height: mainSize)
        return constraints.constrain(size)
    }

    private func flexOf(_ child: RenderBox) -> Int {
        (child.parentData as? FlexParentData)?.flex ?? 0
    }
}
