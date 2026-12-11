import AdigaFoundation
import AdigaGraphics
import AdigaPlatform

/// Runs the render pipeline over dirty nodes: layout, then paint, then (stubbed) compositing and semantics.
///
/// Nodes register themselves when they become dirty. Layout runs shallow first, paint runs deep first.
/// Not yet: compositing bits, semantics, and a layer tree. `drawFrame()` returns one picture for the root.
public final class PipelineOwner {
    /// The root of the render tree, or nil.
    public private(set) var rootNode: RenderBox?

    /// The constraints the root is laid out with. Layout of the root is skipped until these are set.
    public private(set) var rootConstraints: BoxConstraints?

    private var nodesNeedingLayout: [ObjectIdentifier: RenderObject] = [:]
    private var nodesNeedingPaint: [ObjectIdentifier: RenderObject] = [:]

    /// Called each time a render object schedules layout or paint, including changes made during a frame.
    /// The embedder decides whether that needs a frame. `AppRuntime` sets it.
    public var onNeedsFrame: (() -> Void)?

    /// Runs `work` on the UI thread after `delay`. Timed gestures (long press) use it. `AppRuntime` sets it. Nil in a
    /// tree without a runtime, where timed gestures cannot fire.
    public var scheduleGestureWork: (@MainActor (Duration, @escaping @MainActor () -> Void) -> Void)?

    /// Which node has keyboard focus for this app. `Focus` widgets attach their nodes to it.
    public var focusManager: FocusManager?
    /// The caret rectangle of the focused text field, in window coordinates, from its last paint. Nil when no field has
    /// focus. The runtime passes it to the host for the input method's candidate window.
    public var textInputRect: Rect?

    private var nativeWidgets: [ObjectIdentifier: RenderNativeWidget] = [:]

    /// Where each attached `NativeWidget` is, in window coordinates, ordered by id. Read after layout, so it follows
    /// the current offsets even when a widget's own picture was reused. The runtime sends it to the host.
    public var nativeLayers: [NativeLayerDescriptor] {
        nativeWidgets.values.map { $0.descriptor() }.sorted { $0.id < $1.id }
    }

    func registerNativeWidget(_ widget: RenderNativeWidget) {
        nativeWidgets[ObjectIdentifier(widget)] = widget
    }

    func unregisterNativeWidget(_ widget: RenderNativeWidget) {
        nativeWidgets[ObjectIdentifier(widget)] = nil
    }

    /// The semantics tree of the last frame, or nil with no root. Screen readers read it.
    public private(set) var semanticsRoot: SemanticsNode?

    /// Called after `flushSemantics` rebuilds the tree, so an embedder can publish it.
    public var onSemanticsChanged: (() -> Void)?

    /// `true` when layout or a semantic box changed since the tree was last built.
    private var semanticsDirty = true

    /// Measures text for text render objects. `AppRuntime` sets it from the backend. The default estimates glyph
    /// widths, which is enough for layout in a tree without a runtime.
    public var textLayout: any TextLayoutEngine = ApproximateTextLayout()

    /// Timers for render objects that animate, or nil when no runtime drives the tree. `AppRuntime` sets it.
    public var timers: FrameTimers?

    /// Creates an owner with no root and no focus manager. `AppRuntime` sets `focusManager` and `textLayout`.
    public init() {}

    /// Sets the root of the tree. The previous root is detached.
    public func setRootNode(_ node: RenderBox?) {
        guard node !== rootNode else { return }
        rootNode?.detach()
        rootNode = node
        node?.attach(to: self)
    }

    /// Sets the constraints for the root and schedules it for layout when they change.
    public func setRootConstraints(_ constraints: BoxConstraints) {
        guard constraints != rootConstraints else { return }
        rootConstraints = constraints
        rootNode?.markNeedsLayout()
    }

    /// Records a relayout boundary that needs layout. Called by `RenderObject`.
    func scheduleLayout(_ node: RenderObject) {
        nodesNeedingLayout[ObjectIdentifier(node)] = node
        onNeedsFrame?()
    }

    /// Records a repaint boundary that needs paint. Called by `RenderObject`.
    func scheduleRepaint(_ node: RenderObject) {
        nodesNeedingPaint[ObjectIdentifier(node)] = node
        onNeedsFrame?()
    }

    /// Lays out every scheduled boundary, shallow first. Layout may schedule more; those run too.
    public func flushLayout() {
        if !nodesNeedingLayout.isEmpty {
            semanticsDirty = true
        }
        while !nodesNeedingLayout.isEmpty {
            let pending = nodesNeedingLayout.values.sorted { $0.depth < $1.depth }
            nodesNeedingLayout.removeAll()
            for node in pending where node.owner === self && node.needsLayout {
                if let root = rootNode, node === root {
                    if let constraints = rootConstraints {
                        root.layout(constraints)
                    }
                } else {
                    node.relayoutBoundary()
                }
            }
        }
    }

    /// Stub. Not yet: compositing bits (no layer tree in M1).
    public func flushCompositingBits() {}

    /// Records the picture of every scheduled repaint boundary, deepest first.
    public func flushPaint() {
        let pending = nodesNeedingPaint.values.sorted { $0.depth > $1.depth }
        nodesNeedingPaint.removeAll()
        for node in pending where node.owner === self {
            node.recordIfNeeded()
        }
    }

    /// Rebuilds the semantics tree when layout or a semantic box changed since the last frame.
    public func flushSemantics() {
        guard semanticsDirty else { return }
        semanticsDirty = false
        guard let rootNode else {
            semanticsRoot = nil
            onSemanticsChanged?()
            return
        }
        let children = semanticsNodes(for: rootNode, origin: .zero)
        semanticsRoot = SemanticsNode(
            rect: Rect.fromOriginSize(.zero, rootNode.size), label: nil, role: .none, children: children,
            performTap: nil)
        onSemanticsChanged?()
    }

    /// Marks the semantics tree for rebuild on the next frame. Semantic boxes call it when they change.
    public func markSemanticsDirty() {
        semanticsDirty = true
    }

    /// The semantic nodes at or below `object`, whose origin in root coordinates is `origin`. A box without
    /// semantics passes its children's nodes through.
    private func semanticsNodes(for object: RenderObject, origin: Offset) -> [SemanticsNode] {
        if let semantic = object as? RenderSemantics, semantic.isHidden {
            return []
        }
        var childNodes: [SemanticsNode] = []
        object.visitChildren { child in
            let offset = (object as? RenderBox).map { $0.boxOffset(of: child) } ?? .zero
            childNodes += semanticsNodes(for: child, origin: origin + offset)
        }
        guard let semantic = object as? RenderSemantics else { return childNodes }
        let rect = Rect.fromOriginSize(origin, semantic.size)
        return [
            SemanticsNode(
                rect: rect, label: semantic.label, role: semantic.role, children: childNodes,
                performTap: semantic.onTap, hint: semantic.hint, value: semantic.value,
                isToggled: semantic.isToggled)
        ]
    }

    /// Runs one frame: layout, compositing bits, paint, semantics. Returns the root's picture, or nil with no root.
    public func drawFrame() -> Picture? {
        flushLayout()
        flushCompositingBits()
        flushPaint()
        flushSemantics()
        guard let root = rootNode else { return nil }
        var canvas = Canvas()
        root.paintNode(into: &canvas, offset: .zero)
        return canvas.finish()
    }
}
