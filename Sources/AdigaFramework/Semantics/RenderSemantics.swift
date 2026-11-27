import AdigaFoundation

/// A box that gives its child a label, role and tap action for screen readers (Flutter's RenderSemantics, M3 subset).
/// It does not change layout or painting. Changes mark the semantics tree for rebuild on the next frame.
public final class RenderSemantics: RenderProxyBox {
    /// The label a screen reader speaks.
    public var label: String? {
        didSet {
            if oldValue != label {
                owner?.markSemanticsDirty()
            }
        }
    }

    /// The role a screen reader announces.
    public var role: SemanticsRole {
        didSet {
            if oldValue != role {
                owner?.markSemanticsDirty()
            }
        }
    }

    /// Runs when a screen reader presses the node. Setting it, even to a new closure, marks the tree dirty.
    public var onTap: (@MainActor () -> Void)? {
        didSet {
            owner?.markSemanticsDirty()
        }
    }

    /// Creates a semantic box with `label`, `role` and `onTap`.
    public init(label: String?, role: SemanticsRole, onTap: (@MainActor () -> Void)?) {
        self.label = label
        self.role = role
        self.onTap = onTap
        super.init()
    }
}
