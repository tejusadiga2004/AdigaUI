import AdigaFoundation
import AdigaGraphics

/// Parent data for `RenderStack` children: where a positioned child sits and how big it is (Flutter's StackParentData).
/// A child with no edge and no size set is not positioned. It sits at the top left.
public final class StackParentData: BoxParentData {
    /// Distance from the left edge, or nil.
    public var left: Double?
    /// Distance from the top edge, or nil.
    public var top: Double?
    /// Distance from the right edge, or nil.
    public var right: Double?
    /// Distance from the bottom edge, or nil.
    public var bottom: Double?
    /// Fixed width, or nil.
    public var width: Double?
    /// Fixed height, or nil.
    public var height: Double?

    /// True when any edge or size is set.
    public var isPositioned: Bool {
        left != nil || top != nil || right != nil || bottom != nil || width != nil || height != nil
    }
}

/// How the children that are not positioned are constrained in a `Stack` (Flutter's StackFit).
public enum StackFit: Hashable, Sendable {
    /// They are laid out loosely, so each may be smaller than the stack. The stack is as big as the biggest of them.
    case loose
    /// They are forced to fill the stack's biggest bounded size.
    case expand
    /// They receive the stack's own constraints unchanged.
    case passthrough
}

/// Lays its children over one another (Flutter's RenderStack, M1 subset).
///
/// Children that are not positioned are constrained by `fit` and placed by `alignment` (default top left). They size the
/// stack when there are any, except with `.expand`, which sizes it to its biggest bounded size. Without them, the stack
/// takes the biggest bounded size, or the smallest allowed size. Positioned children are placed from their edges and
/// sized by their edges or their width and height.
public final class RenderStack: RenderBox {
    /// Where each child that is not positioned sits in the stack.
    public var alignment: Alignment {
        didSet {
            if oldValue != alignment {
                markNeedsLayout()
            }
        }
    }

    /// How each child that is not positioned is constrained.
    public var fit: StackFit {
        didSet {
            if oldValue != fit {
                markNeedsLayout()
            }
        }
    }

    /// Creates a stack.
    public init(alignment: Alignment = .topLeft, fit: StackFit = .loose) {
        self.alignment = alignment
        self.fit = fit
        super.init()
    }

    private var boxes: [RenderBox] {
        renderChildren.compactMap { $0 as? RenderBox }
    }

    public override func setupParentData(_ child: RenderObject) {
        if !(child.parentData is StackParentData) {
            child.parentData = StackParentData()
        }
    }

    public override func performLayout(constraints: BoxConstraints) -> Size {
        let children = boxes
        let unpositioned = children.filter { !isPositioned($0) }
        // The biggest size the stack may take, used by `.expand`.
        let biggest = BoxConstraints(
            minWidth: constraints.hasBoundedWidth ? constraints.maxWidth : constraints.minWidth,
            maxWidth: constraints.hasBoundedWidth ? constraints.maxWidth : constraints.minWidth,
            minHeight: constraints.hasBoundedHeight ? constraints.maxHeight : constraints.minHeight,
            maxHeight: constraints.hasBoundedHeight ? constraints.maxHeight : constraints.minHeight)
        let childConstraints: BoxConstraints
        switch fit {
        case .loose: childConstraints = constraints.loosened
        case .expand: childConstraints = biggest
        case .passthrough: childConstraints = constraints
        }

        var sizedWidth = 0.0
        var sizedHeight = 0.0
        for child in unpositioned {
            child.layout(childConstraints, parentUsesSize: true)
            sizedWidth = Swift.max(sizedWidth, child.size.width)
            sizedHeight = Swift.max(sizedHeight, child.size.height)
        }

        let hasUnpositioned = !unpositioned.isEmpty
        let expands = hasUnpositioned && fit == .expand
        let width: Double
        let height: Double
        if expands {
            width = constraints.hasBoundedWidth ? constraints.maxWidth : sizedWidth
            height = constraints.hasBoundedHeight ? constraints.maxHeight : sizedHeight
        } else if hasUnpositioned {
            width = sizedWidth
            height = sizedHeight
        } else {
            width = constraints.hasBoundedWidth ? constraints.maxWidth : constraints.minWidth
            height = constraints.hasBoundedHeight ? constraints.maxHeight : constraints.minHeight
        }
        let size = constraints.constrain(Size(width: width, height: height))

        for child in unpositioned {
            let slot = alignment.inscribe(child.size, in: Rect.fromOriginSize(.zero, size))
            setBoxOffset(Offset(dx: slot.left, dy: slot.top), for: child)
        }
        for child in children where isPositioned(child) {
            layoutPositioned(child, in: size)
        }
        return size
    }

    public override func hitTestChildren(_ result: inout HitTestResult, position: Offset) -> Bool {
        for child in boxes.reversed() {
            if child.hitTest(&result, position: position - boxOffset(of: child)) {
                return true
            }
        }
        return false
    }

    public override func paint(into canvas: inout Canvas, offset: Offset) {
        for child in boxes {
            child.paintNode(into: &canvas, offset: offset + boxOffset(of: child))
        }
    }

    private func isPositioned(_ child: RenderBox) -> Bool {
        (child.parentData as? StackParentData)?.isPositioned ?? false
    }

    /// Sizes a positioned child from its edges or its fixed size, then places it.
    private func layoutPositioned(_ child: RenderBox, in size: Size) {
        guard let data = child.parentData as? StackParentData else { return }
        let horizontal = axisRange(start: data.left, end: data.right, length: data.width, extent: size.width)
        let vertical = axisRange(start: data.top, end: data.bottom, length: data.height, extent: size.height)
        child.layout(
            BoxConstraints(
                minWidth: horizontal.lower, maxWidth: horizontal.upper,
                minHeight: vertical.lower, maxHeight: vertical.upper),
            parentUsesSize: true)
        let x = data.left ?? (data.right.map { size.width - $0 - child.size.width } ?? 0)
        let y = data.top ?? (data.bottom.map { size.height - $0 - child.size.height } ?? 0)
        setBoxOffset(Offset(dx: x, dy: y), for: child)
    }

    /// The allowed range along one axis. Both edges fix the length. A length fixes it. Otherwise it is loose.
    private func axisRange(
        start: Double?, end: Double?, length: Double?, extent: Double
    ) -> (lower: Double, upper: Double) {
        if let start, let end {
            let fixed = Swift.max(0, extent - start - end)
            return (fixed, fixed)
        }
        if let length {
            return (length, length)
        }
        return (0, extent)
    }
}
