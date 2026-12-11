import AdigaFoundation
import AdigaGraphics
import AdigaPlatform

/// A box that shows content from outside the framework: a native layer that an embedder puts beneath the framework's
/// own layer (an external Metal renderer on macOS, for example).
///
/// The widget lays out like a box. Each frame it cuts a transparent hole in the frame where it sits, and reports its
/// rectangle to the host (`PlatformHost.setNativeLayers`), which moves the native layer registered under `id` to match.
/// Widgets painted after it, such as a child of a `Stack`, draw on top of the native content.
///
/// Limits:
/// - The native layer is always beneath the framework's pixels. Nothing can draw over the framework from outside.
/// - The reported rectangle and clip follow the offsets, transforms and clip boxes above the widget, but as bounding
///   boxes. A rotated widget's native layer is not rotated, and a clip path or oval clips the layer to its bounds.
/// - Pointer events reach the native side through `onPointer`. Keys do not: put the widget under a `Focus` for that.
/// - The hole is cut with `BlendMode.clear`, which the Skia backend supports and the software backend ignores.
/// - Run the app with a transparent `background` so the unpainted window area does not cover the native layer.
/// - Supported hosts: macOS with Metal presentation, Windows with `.d3d12Layered` presentation, and Linux (Wayland).
public struct NativeWidget: LeafRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Names the native layer. The embedder keys the layer it was given by this id. Keep it unique in the window.
    public var id: String
    /// The width, or nil to fill the width offered. With an unbounded width, nil gives the smallest width allowed.
    public var width: Double?
    /// The height, or nil to fill the height offered. With an unbounded height, nil gives the smallest height allowed.
    public var height: Double?
    /// Receives the pointer events over the widget, with `position` in the widget's own coordinates (logical points,
    /// origin at its top left). A press over the widget starts a capture: its moves and release arrive here even when the
    /// pointer leaves the widget, as with a drag. Scroll, pinch and hover arrive while the pointer is over it. Setting
    /// this makes the whole box take hits, so widgets beneath it in a `Stack` no longer do.
    public var onPointer: (@MainActor (PointerEvent) -> Void)?

    /// Creates a native widget.
    public init(
        key: Key? = nil, id: String, width: Double? = nil, height: Double? = nil,
        onPointer: (@MainActor (PointerEvent) -> Void)? = nil
    ) {
        self.key = key
        self.id = id
        self.width = width
        self.height = height
        self.onPointer = onPointer
    }

    /// Creates a `RenderNativeWidget` with these settings.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderNativeWidget(id: id, preferredWidth: width, preferredHeight: height, onPointer: onPointer)
    }

    /// Pushes the settings into an existing `RenderNativeWidget`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let box = renderObject as? RenderNativeWidget else { return }
        box.id = id
        box.preferredWidth = width
        box.preferredHeight = height
        box.onPointer = onPointer
    }
}

/// The render object of `NativeWidget`. It cuts a hole in the frame and registers its window rectangle with the
/// `PipelineOwner`, which the runtime reads each frame.
public final class RenderNativeWidget: RenderBox {
    /// Names the native layer.
    public var id: String

    /// The width, or nil to fill the width offered.
    public var preferredWidth: Double? {
        didSet {
            if oldValue != preferredWidth {
                markNeedsLayout()
            }
        }
    }

    /// The height, or nil to fill the height offered.
    public var preferredHeight: Double? {
        didSet {
            if oldValue != preferredHeight {
                markNeedsLayout()
            }
        }
    }

    /// Receives pointer events in this box's coordinates. See `NativeWidget.onPointer`.
    public var onPointer: (@MainActor (PointerEvent) -> Void)?

    /// Creates a native box.
    public init(
        id: String, preferredWidth: Double? = nil, preferredHeight: Double? = nil,
        onPointer: (@MainActor (PointerEvent) -> Void)? = nil
    ) {
        self.id = id
        self.preferredWidth = preferredWidth
        self.preferredHeight = preferredHeight
        self.onPointer = onPointer
        super.init()
    }

    /// Takes hits over the whole box when it has a pointer handler, so the events reach it and not what is beneath.
    public override func hitTestSelf(_ position: Offset) -> Bool {
        onPointer != nil
    }

    public override func performLayout(constraints: BoxConstraints) -> Size {
        let width = preferredWidth ?? (constraints.maxWidth.isFinite ? constraints.maxWidth : constraints.minWidth)
        let height = preferredHeight ?? (constraints.maxHeight.isFinite ? constraints.maxHeight : constraints.minHeight)
        return constraints.constrain(Size(width: width, height: height))
    }

    /// Cuts the box out of the frame, so the native layer beneath shows through.
    public override func paint(into canvas: inout Canvas, offset: Offset) {
        canvas.drawRect(
            Rect.fromLTWH(offset.dx, offset.dy, size.width, size.height),
            Paint(color: .transparent, isAntiAlias: false, blendMode: .clear))
    }

    /// Where this box is in the window: the matrix from its own coordinates to window coordinates, and the part of the
    /// window that the clip boxes above it leave visible (nil for no limit). Sums parent offsets, and applies each
    /// `RenderTransform` and clip box on the way up.
    func windowGeometry() -> (matrix: Matrix4, clip: Rect?) {
        var matrix = Matrix4.identity
        // The clip, kept in the coordinates of the node being visited, and carried up with each step.
        var clip: Rect?
        var node: RenderObject = self
        while true {
            // From `node`'s coordinates to its parent's: the node's offset in the parent.
            var step = Matrix4.identity
            if let offset = (node.parentData as? BoxParentData)?.offset {
                step = Matrix4.translation(offset.dx, offset.dy)
            }
            guard let parent = node.parent else {
                matrix = step * matrix
                clip = clip.map { step.transformRect($0) }
                break
            }
            // Then through the parent's own transform, which moves its children about its pivot.
            if let transform = parent as? RenderTransform {
                let pivot = transform.pivotOffset
                step =
                    Matrix4.translation(pivot.dx, pivot.dy) * transform.matrix
                    * Matrix4.translation(-pivot.dx, -pivot.dy) * step
            }
            matrix = step * matrix
            clip = clip.map { step.transformRect($0) }
            if let limit = Self.clipBounds(of: parent) {
                clip = clip.map { Self.intersection($0, limit) } ?? limit
            }
            node = parent
        }
        return (matrix, clip)
    }

    /// The box a clipping parent limits its children to, in the parent's coordinates, or nil for other parents.
    private static func clipBounds(of node: RenderObject) -> Rect? {
        guard node is RenderClipRect || node is RenderClipRRect || node is RenderClipOval,
            let box = node as? RenderBox
        else { return nil }
        return Rect.fromOriginSize(.zero, box.size)
    }

    private static func intersection(_ a: Rect, _ b: Rect) -> Rect {
        let left = Swift.max(a.left, b.left)
        let top = Swift.max(a.top, b.top)
        // An empty overlap becomes an empty rectangle at the corner, which the host reads as "nothing visible".
        return Rect(left: left, top: top, right: Swift.max(left, Swift.min(a.right, b.right)),
                    bottom: Swift.max(top, Swift.min(a.bottom, b.bottom)))
    }

    /// The descriptor for the host: the box's bounding rectangle in window coordinates, and its clip.
    func descriptor() -> NativeLayerDescriptor {
        let geometry = windowGeometry()
        let rect = geometry.matrix.transformRect(Rect.fromOriginSize(.zero, size))
        return NativeLayerDescriptor(id: id, rect: rect, clip: geometry.clip)
    }

    /// Converts a window position to this box's coordinates, or nil when the transform above it cannot be inverted.
    func localPosition(ofWindow position: Offset) -> Offset? {
        windowGeometry().matrix.inverted()?.transformPoint(position)
    }

    override func attach(to owner: PipelineOwner) {
        super.attach(to: owner)
        owner.registerNativeWidget(self)
    }

    override func detach() {
        owner?.unregisterNativeWidget(self)
        super.detach()
    }
}
