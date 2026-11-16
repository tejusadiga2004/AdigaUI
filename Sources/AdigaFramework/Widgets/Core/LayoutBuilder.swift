import AdigaFoundation

/// Builds its child from the constraints it is laid out with (Flutter's LayoutBuilder, deferred form).
///
/// The first frame lays out with no child. The element rebuilds the child with the constraints in the next build
/// phase, and a new size rebuilds it the same way, so a child built for new constraints appears one frame later.
/// See `RenderLayoutBuilder`.
public struct LayoutBuilder: RenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Returns the child for the given constraints. Called on each rebuild.
    public var builder: @MainActor (any BuildContext, BoxConstraints) -> any Widget

    /// Creates a layout builder.
    public init(key: Key? = nil, builder: @escaping @MainActor (any BuildContext, BoxConstraints) -> any Widget) {
        self.key = key
        self.builder = builder
    }

    /// Creates a `RenderLayoutBuilder`.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderLayoutBuilder()
    }

    /// Nothing to update here: the element reads the builder on each rebuild.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {}

    /// Creates a `LayoutBuilderElement`.
    public func createElement() -> Element {
        LayoutBuilderElement(self)
    }
}

/// Element for `LayoutBuilder`. It owns the child built from the last constraints that the render object reported.
@MainActor
final class LayoutBuilderElement: RenderObjectElement {
    private var child: Element?

    public override func performMount() {
        super.performMount()
        (renderObject as? RenderLayoutBuilder)?.onConstraintsChanged = { [weak self] _ in
            MainActor.assumeIsolated {
                self?.markNeedsBuild()
            }
        }
    }

    /// A rebuild reconciles the child for the render object's current constraints.
    public override func performRebuild() {
        reconcileChildren()
    }

    public override func visitChildren(_ visitor: (Element) -> Void) {
        if let child {
            visitor(child)
        }
    }

    /// Builds the child for the render object's last constraints. Without any, there is no child yet.
    public override func reconcileChildren() {
        guard let widget = widget as? LayoutBuilder else {
            preconditionFailure("LayoutBuilderElement requires a LayoutBuilder")
        }
        let constraints = (renderObject as? RenderLayoutBuilder)?.constraints
        let built = constraints.map { widget.builder(self, $0) }
        child = updateChild(child, built, slot: nil)
    }

    override func forgetChild(_ removed: Element) {
        if child === removed {
            child = nil
        }
    }

    public override func performUnmount() {
        child = nil
        super.performUnmount()
    }
}
