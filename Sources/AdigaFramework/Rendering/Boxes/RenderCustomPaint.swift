import AdigaFoundation
import AdigaGraphics

/// Draws with its own code in the box's coordinates (Flutter's CustomPainter, M1 subset).
public protocol CustomPainter {
    /// Draws into `canvas`. The origin is the box's top-left corner and `size` is the box size.
    func paint(_ canvas: inout Canvas, size: Size)

    /// Whether a change from `oldPainter` needs a repaint. Defaults to `true`.
    func shouldRepaint(_ oldPainter: any CustomPainter) -> Bool
}

extension CustomPainter {
    /// Default: repaint on every change.
    public func shouldRepaint(_ oldPainter: any CustomPainter) -> Bool {
        true
    }
}

/// Sizes to its child, or to the smallest allowed size without one, and paints `painter` under its child
/// (Flutter's RenderCustomPaint, M1 subset: no hit testing of the painter).
public final class RenderCustomPaint: RenderProxyBox {
    private(set) var painter: (any CustomPainter)?

    /// Creates a custom paint box with an optional painter and child.
    public init(painter: (any CustomPainter)?, child: RenderBox? = nil) {
        self.painter = painter
        super.init()
        self.child = child
    }

    /// Replaces the painter. Repaints only when the new painter asks for it.
    public func updatePainter(_ newPainter: (any CustomPainter)?) {
        let needsRepaint: Bool
        if let old = painter, let new = newPainter {
            needsRepaint = new.shouldRepaint(old)
        } else {
            needsRepaint = true
        }
        painter = newPainter
        if needsRepaint {
            markNeedsPaint()
        }
    }

    public override func performLayout(constraints: BoxConstraints) -> Size {
        guard child != nil else {
            return constraints.smallest
        }
        return super.performLayout(constraints: constraints)
    }

    public override func paint(into canvas: inout Canvas, offset: Offset) {
        if let painter {
            canvas.save()
            canvas.translate(offset)
            painter.paint(&canvas, size: size)
            canvas.restore()
        }
        super.paint(into: &canvas, offset: offset)
    }
}
