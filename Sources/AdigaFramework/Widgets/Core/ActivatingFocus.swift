import AdigaFoundation

/// A focusable button-like area: Enter or Space runs `onActivate` while it has focus (E13, keyboard activation). A tap
/// on it gives it focus, as with `Focus`. The caller keeps `node` across rebuilds, so the focus stays on the same button.
public struct ActivatingFocus: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The node this area uses. Keep it across rebuilds.
    public var node: FocusNode
    /// Runs when Enter or Space is pressed while the node has focus.
    public var onActivate: @MainActor () -> Void
    /// The child, usually the button's visible content.
    public var child: (any Widget)?

    /// Creates an activatable focusable area for `node` around `child`.
    public init(
        key: Key? = nil, node: FocusNode, onActivate: @escaping @MainActor () -> Void, child: (any Widget)? = nil
    ) {
        self.key = key
        self.node = node
        self.onActivate = onActivate
        self.child = child
    }

    /// Sets the node's key handler, and builds the focusable area around the child.
    public func build(context: any BuildContext) -> any Widget {
        let action = onActivate
        node.onKey = { event in
            guard event.isDown, event.key == "Enter" || event.key == "Space" else { return false }
            action()
            return true
        }
        return Focus(key: key, node: node, child: child)
    }
}
