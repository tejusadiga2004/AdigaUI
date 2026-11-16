import AdigaFoundation
import AdigaGraphics

/// Gives its child the size of `aspectRatio` (width over height) within its constraints (Flutter's RenderAspectRatio).
/// The width is the largest allowed width. A bounded height that is smaller takes priority.
/// Not yet: the ratio is applied after the constraints clamp the size, so an extreme ratio can break it.
public final class RenderAspectRatio: RenderProxyBox {
    /// Width over height. Must be positive.
    public var aspectRatio: Double {
        didSet {
            if oldValue != aspectRatio {
                markNeedsLayout()
            }
        }
    }

    /// Creates an aspect-ratio box with an optional child.
    public init(aspectRatio: Double, child: RenderBox? = nil) {
        precondition(aspectRatio > 0, "aspectRatio must be positive")
        self.aspectRatio = aspectRatio
        super.init()
        self.child = child
    }

    public override func performLayout(constraints: BoxConstraints) -> Size {
        var width: Double
        var height: Double
        if constraints.hasBoundedWidth {
            width = constraints.maxWidth
            height = width / aspectRatio
            if constraints.hasBoundedHeight, height > constraints.maxHeight {
                height = constraints.maxHeight
                width = height * aspectRatio
            }
        } else if constraints.hasBoundedHeight {
            height = constraints.maxHeight
            width = height * aspectRatio
        } else {
            width = constraints.minWidth
            height = width / aspectRatio
        }
        let size = constraints.constrain(Size(width: width, height: height))
        if let child {
            child.layout(.tight(size), parentUsesSize: true)
            setBoxOffset(.zero, for: child)
        }
        return size
    }
}

/// How `FittedBox` scales its child into its box (Flutter's BoxFit, the subset M1 supports).
public enum BoxFit: Hashable, Sendable {
    /// Scales uniformly so the child fits inside the box.
    case contain
    /// Scales uniformly so the child covers the box.
    case cover
    /// Scales the child to the box width and height separately.
    case fill
    /// Keeps the child at its own size.
    case none
}

/// Scales its child to fit its box by `fit` and centers it (Flutter's RenderFittedBox).
///
/// The child is laid out with no maximum size, and the box takes the biggest bounded size. Hit tests use the same
/// scale. Not yet: alignment other than center, and `scaleDown`.
public final class RenderFittedBox: RenderProxyBox {
    /// How the child scales.
    public var fit: BoxFit {
        didSet {
            if oldValue != fit {
                markNeedsLayout()
            }
        }
    }

    /// Creates a fitted box with an optional child.
    public init(fit: BoxFit, child: RenderBox? = nil) {
        self.fit = fit
        super.init()
        self.child = child
    }

    public override func performLayout(constraints: BoxConstraints) -> Size {
        guard let child else {
            return constraints.constrain(.zero)
        }
        child.layout(
            BoxConstraints(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity), parentUsesSize: true)
        setBoxOffset(.zero, for: child)
        let width = constraints.hasBoundedWidth ? constraints.maxWidth : child.size.width
        let height = constraints.hasBoundedHeight ? constraints.maxHeight : child.size.height
        return constraints.constrain(Size(width: width, height: height))
    }

    /// The uniform-or-not scale and the offset that place the child in the box.
    private func placement() -> (scaleX: Double, scaleY: Double, dx: Double, dy: Double) {
        guard let child, child.size.width > 0, child.size.height > 0 else {
            return (1, 1, 0, 0)
        }
        let sx = size.width / child.size.width
        let sy = size.height / child.size.height
        let scaleX: Double
        let scaleY: Double
        switch fit {
        case .contain:
            scaleX = Swift.min(sx, sy)
            scaleY = scaleX
        case .cover:
            scaleX = Swift.max(sx, sy)
            scaleY = scaleX
        case .fill:
            scaleX = sx
            scaleY = sy
        case .none:
            scaleX = 1
            scaleY = 1
        }
        let dx = (size.width - child.size.width * scaleX) / 2
        let dy = (size.height - child.size.height * scaleY) / 2
        return (scaleX, scaleY, dx, dy)
    }

    public override func paint(into canvas: inout Canvas, offset: Offset) {
        guard let child else { return }
        let place = placement()
        canvas.save()
        canvas.translate(offset + Offset(dx: place.dx, dy: place.dy))
        canvas.transform(Matrix4.scale(place.scaleX, place.scaleY))
        child.paintNode(into: &canvas, offset: .zero)
        canvas.restore()
    }

    public override func hitTestChildren(_ result: inout HitTestResult, position: Offset) -> Bool {
        guard let child else { return false }
        let place = placement()
        guard place.scaleX != 0, place.scaleY != 0 else { return false }
        let local = Offset(
            dx: (position.dx - place.dx) / place.scaleX,
            dy: (position.dy - place.dy) / place.scaleY)
        return child.hitTest(&result, position: local)
    }
}
