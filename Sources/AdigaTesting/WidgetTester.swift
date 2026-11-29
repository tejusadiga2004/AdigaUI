import AdigaFoundation
import AdigaFramework
import AdigaGraphics
import AdigaPlatform
import AdigaRenderer
import AdigaSoftware

/// Runs a widget tree with no window, for tests (E19-S1): pumps frames, finds widgets in the element tree, and taps them.
///
/// Positions are logical points with the origin at the top left of the window, as in `PointerEvent`.
/// Taps are sent as a press and a release at the centre of the widget's first box, then one frame is pumped.
@MainActor
public final class WidgetTester {
    /// The runtime for the widget tree most recently given to `init` or `pumpWidget`.
    public private(set) var runtime: AppRuntime
    private let width: Int
    private let height: Int
    private let backend: any RenderBackend

    /// Starts `app` in a window of `width` by `height` points.
    public init(_ app: any Widget, width: Int = 320, height: Int = 480, backend: any RenderBackend = SoftwareBackend()) {
        self.width = width
        self.height = height
        self.backend = backend
        runtime = Self.makeRuntime(app, width: width, height: height, backend: backend)
    }

    /// Replaces the widget tree with `app`, as a new app start would. Previous state is discarded.
    public func pumpWidget(_ app: any Widget) {
        runtime = Self.makeRuntime(app, width: width, height: height, backend: backend)
    }

    /// Runs one frame if one is scheduled, and returns what was drawn.
    @discardableResult
    public func pump() -> Framebuffer? {
        runtime.pumpFrame()
    }

    /// Every element in the tree whose widget is a `type`, in tree order.
    public func find<W: Widget>(_ type: W.Type) -> [Element] {
        collect { $0.widget is W }
    }

    /// Every element whose widget has `key`, in tree order.
    public func find(key: Key) -> [Element] {
        collect { $0.widget.key == key }
    }

    /// Every `Text` element showing exactly `text`, in tree order.
    public func find(text: String) -> [Element] {
        collect { ($0.widget as? Text)?.text == text }
    }

    /// Taps the centre of `element`. Returns false when the element has no box on screen (not laid out, or not built).
    @discardableResult
    public func tap(_ element: Element) -> Bool {
        guard let box = firstRenderBox(in: element), box.size.width > 0, box.size.height > 0 else { return false }
        let origin = screenOrigin(of: box)
        let point = Offset(dx: origin.dx + box.size.width / 2, dy: origin.dy + box.size.height / 2)
        _ = runtime.handlePointerEvent(PointerEvent(phase: .down, position: point))
        _ = runtime.handlePointerEvent(PointerEvent(phase: .up, position: point))
        runtime.pumpFrame()
        return true
    }

    // MARK: - Helpers

    /// Starts the app and runs its first frame, which mounts the element tree, so finders work straight away.
    private static func makeRuntime(_ app: any Widget, width: Int, height: Int, backend: any RenderBackend) -> AppRuntime {
        let runtime = runApp(app, host: HeadlessPlatform(), surface: HeadlessSurface(width: width, height: height), backend: backend)
        runtime.pumpFrame()
        return runtime
    }

    private func collect(where matches: (Element) -> Bool) -> [Element] {
        guard let root = runtime.rootElement else { return [] }
        var found: [Element] = []
        func visit(_ element: Element) {
            if matches(element) {
                found.append(element)
            }
            element.visitChildren(visit)
        }
        visit(root)
        return found
    }

    /// The first render box at or below `element`, in tree order.
    private func firstRenderBox(in element: Element) -> RenderBox? {
        if let renderElement = element as? RenderObjectElement, let box = renderElement.renderObject as? RenderBox {
            return box
        }
        var found: RenderBox?
        element.visitChildren { child in
            if found == nil {
                found = firstRenderBox(in: child)
            }
        }
        return found
    }

    /// The top left of `box` in window coordinates: each box's offset within its parent, added up to the root.
    private func screenOrigin(of box: RenderBox) -> Offset {
        var x = 0.0
        var y = 0.0
        var node: RenderObject? = box
        while let current = node {
            if let parentData = current.parentData as? BoxParentData {
                x += parentData.offset.dx
                y += parentData.offset.dy
            }
            node = current.parent
        }
        return Offset(dx: x, dy: y)
    }
}
