import AdigaFoundation
import AdigaGraphics

/// How the children are distributed along the main axis of a run, or how the runs are distributed across the cross
/// axis (Flutter's WrapAlignment). The cases match `MainAxisAlignment`.
public typealias WrapAlignment = MainAxisAlignment

/// Where a child sits across its run (Flutter's WrapCrossAlignment).
public enum WrapCrossAlignment: Hashable, Sendable {
    /// At the start of the run's cross extent. The default.
    case start
    /// At the end of the run's cross extent.
    case end
    /// In the middle of the run's cross extent.
    case center
}

/// Lays children out along `direction` and starts a new run when the next child would not fit (Flutter's RenderWrap).
/// `spacing` separates children in a run; `runSpacing` separates runs. Each run is as tall or wide as its largest
/// child. Without a bounded main axis, children never wrap.
///
/// `alignment` distributes the space left in each run, measured against the longest run, as Flutter does.
/// `runAlignment` distributes the runs across the cross axis when the box is taller or wider than the runs need.
/// `crossAlignment` places each child within its run's cross extent.
///
/// Not yet: intrinsic sizes.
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

    /// How the children are distributed along each run.
    public var alignment: WrapAlignment {
        didSet {
            if oldValue != alignment {
                markNeedsLayout()
            }
        }
    }

    /// How the runs are distributed across the cross axis.
    public var runAlignment: WrapAlignment {
        didSet {
            if oldValue != runAlignment {
                markNeedsLayout()
            }
        }
    }

    /// Where each child sits across its run.
    public var crossAlignment: WrapCrossAlignment {
        didSet {
            if oldValue != crossAlignment {
                markNeedsLayout()
            }
        }
    }

    /// Creates a wrap along `direction`.
    public init(
        direction: Axis = .horizontal,
        spacing: Double = 0,
        runSpacing: Double = 0,
        alignment: WrapAlignment = .start,
        runAlignment: WrapAlignment = .start,
        crossAlignment: WrapCrossAlignment = .start
    ) {
        self.direction = direction
        self.spacing = spacing
        self.runSpacing = runSpacing
        self.alignment = alignment
        self.runAlignment = runAlignment
        self.crossAlignment = crossAlignment
        super.init()
    }

    /// One line of children, with the space its children take.
    private struct Run {
        var children: [RenderBox] = []
        var main = 0.0
        var cross = 0.0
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

        // Split the children into runs.
        var runs: [Run] = []
        var current = Run()
        for child in boxes {
            child.layout(childMax, parentUsesSize: true)
            let main = horizontal ? child.size.width : child.size.height
            let cross = horizontal ? child.size.height : child.size.width
            if !current.children.isEmpty, bounded, current.main + spacing + main > maxMain {
                runs.append(current)
                current = Run()
            }
            if !current.children.isEmpty {
                current.main += spacing
            }
            current.children.append(child)
            current.main += main
            current.cross = Swift.max(current.cross, cross)
        }
        if !current.children.isEmpty {
            runs.append(current)
        }

        // The size: the longest run along the main axis, and all the runs and their spacing across it.
        let longest = runs.map(\.main).max() ?? 0
        let totalCross = runs.reduce(0.0) { $0 + $1.cross } + runSpacing * Double(Swift.max(0, runs.count - 1))
        let natural = horizontal ? Size(width: longest, height: totalCross) : Size(width: totalCross, height: longest)
        let size = constraints.constrain(natural)
        let mainExtent = horizontal ? size.width : size.height
        let crossExtent = horizontal ? size.height : size.width

        // Place the runs across the cross axis, then the children along each run.
        let (runLeading, runBetween) = runAlignment.distribute(
            leftover: crossExtent - totalCross, count: runs.count)
        var crossPosition = runLeading
        for run in runs {
            let (leading, between) = alignment.distribute(leftover: mainExtent - run.main, count: run.children.count)
            var mainPosition = leading
            for child in run.children {
                let childCross = horizontal ? child.size.height : child.size.width
                let crossOffset: Double
                switch crossAlignment {
                case .start: crossOffset = 0
                case .end: crossOffset = run.cross - childCross
                case .center: crossOffset = (run.cross - childCross) / 2
                }
                let offset =
                    horizontal
                    ? Offset(dx: mainPosition, dy: crossPosition + crossOffset)
                    : Offset(dx: crossPosition + crossOffset, dy: mainPosition)
                setBoxOffset(offset, for: child)
                let childMain = horizontal ? child.size.width : child.size.height
                mainPosition += childMain + spacing + between
            }
            crossPosition += run.cross + runSpacing + runBetween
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
}
