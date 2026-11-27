import AdigaFoundation
import AdigaGraphics

/// Clips its child to the oval inscribed in its box, and takes pointer events only inside that oval. The oval is
/// computed from the box's size at paint and hit-test time, so it follows layout (Flutter's RenderClipOval).
public final class RenderClipOval: RenderProxyBox {
    /// Creates a clipping box with an optional child.
    public init(child: RenderBox? = nil) {
        super.init()
        self.child = child
    }

    /// The oval in the box's coordinates.
    private func oval(at origin: Offset) -> Path {
        var path = Path()
        path.addOval(Rect.fromOriginSize(origin, size))
        return path
    }

    public override func paint(into canvas: inout Canvas, offset: Offset) {
        canvas.save()
        canvas.clipPath(oval(at: offset))
        super.paint(into: &canvas, offset: offset)
        canvas.restore()
    }

    public override func hitTest(_ result: inout HitTestResult, position: Offset) -> Bool {
        guard oval(at: .zero).contains(position) else {
            return false
        }
        return super.hitTest(&result, position: position)
    }
}
