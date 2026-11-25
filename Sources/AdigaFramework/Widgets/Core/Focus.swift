import AdigaFoundation

/// A focusable area (Flutter's Focus, with a node the caller owns). Tapping the child gives it focus.
///
/// The node's `onKey` and `shortcuts` receive key presses while it has focus. Tab and Shift-Tab move focus between
/// the focusable areas in the order they were attached. Call `node.requestFocus()` to take focus from anywhere else.
/// When the widget leaves the tree, the node loses focus and leaves the traversal order.
public struct Focus: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The node this area uses. The caller keeps it, so it can request focus and set handlers.
    public var node: FocusNode
    /// The child. A tap on it gives this area focus.
    public var child: (any Widget)?

    /// Creates a focusable area for `node` around `child`.
    public init(key: Key? = nil, node: FocusNode, child: (any Widget)? = nil) {
        self.key = key
        self.node = node
        self.child = child
    }

    /// Attaches the node, and wraps the child in a tap listener that requests focus.
    public func build(context: any BuildContext) -> any Widget {
        let focusNode = node
        return FocusAttach(
            node: focusNode,
            child: Listener(onTap: { focusNode.requestFocus() }, child: child))
    }
}

/// Attaches `node` to the owner's focus manager while mounted. `Focus` builds this around its child.
public struct FocusAttach: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The node this widget attaches. The caller keeps it, so it can request focus and set handlers.
    public var node: FocusNode
    /// The child.
    public var child: (any Widget)?

    /// Creates a focus widget for `node` around `child`.
    public init(key: Key? = nil, node: FocusNode, child: (any Widget)? = nil) {
        self.key = key
        self.node = node
        self.child = child
    }

    /// Creates a `RenderFocus` for this node.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderFocus(node: node)
    }

    /// Switches the render object to this widget's node.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let focus = renderObject as? RenderFocus else { return }
        focus.setNode(node)
    }
}

/// A transparent box that attaches its node to the owner's focus manager while it is in the tree.
public final class RenderFocus: RenderProxyBox {
    /// The node attached while this box is in the tree.
    private(set) var node: FocusNode
    /// Whether this box has bound its node to a focus manager, so detaching must unbind it.
    private var isBound = false

    /// Creates the box for `node`.
    init(node: FocusNode) {
        self.node = node
        super.init()
    }

    /// Replaces the node. If the box is mounted, the old node loses focus and the new one is attached.
    /// Render code runs on the main thread, so the focus types are reached with `MainActor.assumeIsolated`.
    func setNode(_ newNode: FocusNode) {
        guard newNode !== node else { return }
        let oldNode = node
        if let manager = owner?.focusManager {
            // Only a box with a focus manager touches focus state, and it is always on the main actor.
            MainActor.assumeIsolated {
                oldNode.manager?.unregister(oldNode)
                oldNode.manager = nil
                newNode.manager = manager
                manager.register(newNode)
            }
            isBound = true
        }
        node = newNode
    }

    /// Attaches the node to the owner's focus manager, when the owner has one.
    override func attach(to owner: PipelineOwner) {
        super.attach(to: owner)
        guard let manager = owner.focusManager else { return }
        let focusNode = node
        MainActor.assumeIsolated {
            focusNode.manager = manager
            manager.register(focusNode)
        }
        isBound = true
    }

    /// Detaches the node: it loses focus and no longer receives keys. Does nothing if the node was never bound.
    override func detach() {
        if isBound {
            let focusNode = node
            MainActor.assumeIsolated {
                focusNode.manager?.unregister(focusNode)
                focusNode.manager = nil
            }
            isBound = false
        }
        super.detach()
    }
}
