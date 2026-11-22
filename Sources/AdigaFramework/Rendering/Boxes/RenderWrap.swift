import AdigaFoundation
import AdigaGraphics

/// Lays children out along `direction` and starts a new run when the next child would not fit (Flutter's RenderWrap,
/// M1 subset). `spacing` separates children in a run; `runSpacing` separates runs. Each run is as tall or wide as its
/// largest child. Without a bounded main axis, children never wrap.
///
/// Not yet: run and cross alignment, and intrinsic sizes.
public final class RenderWrap: RenderBox {
    /// The main axis of each run.
    public var direction: Axis {
        didSet {
            if oldValue != direction {
                markNeedsLayout()
            }
        }
    }

    /// Space between children in a run, in logical points.
    public var spacing: Double {
        didSet {
            if oldValue != spacing {
                markNeedsLayout()
            }
        }
    }

    /// Space between runs, in logical points.
    public var runSpacing: Double {
        didSet {
            if oldValue != runSpacing {
                markNeedsLayout()
            }
        }
    }

    /// Creates a wrap along `direction`.
    public init(direction: Axis = .horizontal, spacing: Double = 0, runSpacing: Double = 0) {
        self.direction = direction
        self.spacing = spacing
        self.runSpacing = runSpacing
        super.init()
    }

    private var boxes: [RenderBox] {
        renderChildren.compactMap { $0 as? RenderBox }
    }

    public override func performLayout(constraints: BoxConstraints) -> Size {
        let horizontal = direction == .horizontal
        let maxMain = horizontal ? constraints.maxWidth : constraints.maxHeight
        let bounded = maxMain.isFinite
        let childMax =
            horizontal
            ? BoxConstraints(minWidth: 0, maxWidth: maxMain, minHeight: 0, maxHeight: constraints.maxHeight)
            : BoxConstraints(minWidth: 0, maxWidth: constraints.maxWidth, minHeight: 0, maxHeight: maxMain)

        var runMain = 0.0
        var runCross = 0.0
        var nextRunCross = 0.0
        var longestRun = 0.0
        var inRun = false

        for child in boxes {
            child.layout(childMax, parentUsesSize: true)
            let main = horizontal ? child.size.width : child.size.height
            let cross = horizontal ? child.size.height : child.size.width
            if inRun, bounded, runMain + spacing + main > maxMain {
                nextRunCross += runCross + runSpacing
                runMain = 0
                runCross = 0
                inRun = false
            }
            if inRun {
                runMain += spacing
            }
            let offset =
                horizontal
                ? Offset(dx: runMain, dy: nextRunCross)
                : Offset(dx: nextRunCross, dy: runMain)
            setBoxOffset(offset, for: child)
            runMain += main
            runCross = Swift.max(runCross, cross)
            longestRun = Swift.max(longestRun, runMain)
            inRun = true
        }

        let totalCross = nextRunCross + runCross
        let size =
            horizontal
            ? Size(width: longestRun, height: totalCross)
            : Size(width: totalCross, height: longestRun)
        return constraints.constrain(size)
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
}
