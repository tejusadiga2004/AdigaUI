import AdigaFoundation

/// Attaches `node` to the app's focus manager while the child is mounted (Flutter's Focus, with a node the caller owns).
///
/// The node's `onKey` and `shortcuts` receive key presses while it has focus. Call `node.requestFocus()` to take focus,
/// for example from a `GestureDetector`'s `onTap`. When the widget leaves the tree, the node loses focus.
public struct Focus: SingleChildRenderObjectWidget {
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
                oldNode.manager?.release(oldNode)
                oldNode.manager = nil
                newNode.manager = manager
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
        }
        isBound = true
    }

    /// Detaches the node: it loses focus and no longer receives keys. Does nothing if the node was never bound.
    override func detach() {
        if isBound {
            let focusNode = node
            MainActor.assumeIsolated {
                focusNode.manager?.release(focusNode)
                focusNode.manager = nil
            }
            isBound = false
        }
        super.detach()
    }
}
