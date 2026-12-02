import AdigaFoundation
import AdigaGraphics

/// Gives its child the size of `aspectRatio` (width over height) within its constraints (Flutter's RenderAspectRatio).
/// The width is the largest width that keeps the ratio inside the constraints, so a bounded height that is smaller takes
/// priority. The ratio is kept whenever the constraints allow it. When they cannot (for example a minimum width that
/// needs a taller box than the maximum height allows), the size is clamped and the ratio is lost.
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
        // The widths that keep the ratio inside the constraints: at least the minimum width and the minimum height
        // times the ratio, at most the maximum width and the maximum height times the ratio.
        let low = Swift.max(constraints.minWidth, constraints.minHeight * aspectRatio)
        let high = Swift.min(constraints.maxWidth, constraints.maxHeight * aspectRatio)
        // Prefer the largest width. With no finite limit at all, take the smallest, as before. When the ratio cannot be
        // kept, `high` is still the widest allowed width, and the clamp below keeps the size inside the constraints.
        let width = high.isFinite ? high : low
        let height = width / aspectRatio
        let size = constraints.constrain(Size(width: width, height: height))
        if let child {
            child.layout(.tight(size), parentUsesSize: true)
            setBoxOffset(.zero, for: child)
        }
        return size
    }
}

/// How `FittedBox` scales its child into its box (Flutter's BoxFit).
public enum BoxFit: Hashable, Sendable {
    /// Scales uniformly so the child fits inside the box.
    case contain
    /// Scales uniformly so the child covers the box.
    case cover
    /// Scales the child to the box width and height separately.
    case fill
    /// Keeps the child at its own size.
    case none
    /// Like `contain`, but never enlarges the child: it keeps its own size when that already fits.
    case scaleDown
}

/// Scales its child to fit its box by `fit` and places it by `alignment` (Flutter's RenderFittedBox).
///
/// The child is laid out with no maximum size, and the box takes the biggest bounded size. Hit tests use the same
/// scale.
public final class RenderFittedBox: RenderProxyBox {
    /// How the child scales.
    public var fit: BoxFit {
        didSet {
            if oldValue != fit {
                markNeedsLayout()
            }
        }
    }

    /// Where the scaled child sits in the box. Centered by default.
    public var alignment: Alignment {
        didSet {
            if oldValue != alignment {
                markNeedsLayout()
            }
        }
    }

    /// Creates a fitted box with an optional child.
    public init(fit: BoxFit, alignment: Alignment = .center, child: RenderBox? = nil) {
        self.fit = fit
        self.alignment = alignment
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

    /// The scale and the offset that place the child in the box. Internal so tests can check it.
    func placement() -> (scaleX: Double, scaleY: Double, dx: Double, dy: Double) {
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
        case .scaleDown:
            let contain = Swift.min(sx, sy)
            scaleX = Swift.min(1, contain)
            scaleY = scaleX
        }
        let scaled = Size(width: child.size.width * scaleX, height: child.size.height * scaleY)
        let slot = alignment.inscribe(scaled, in: Rect.fromOriginSize(.zero, size))
        return (scaleX, scaleY, slot.left, slot.top)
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
