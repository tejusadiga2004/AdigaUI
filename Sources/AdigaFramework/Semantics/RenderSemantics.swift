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

    /// A hint a screen reader speaks after the label, or nil.
    public var hint: String? {
        didSet {
            if oldValue != hint {
                owner?.markSemanticsDirty()
            }
        }
    }

    /// The current value a screen reader speaks, or nil.
    public var value: String? {
        didSet {
            if oldValue != value {
                owner?.markSemanticsDirty()
            }
        }
    }

    /// Whether a checkbox, radio or switch is on, or nil.
    public var isToggled: Bool? {
        didSet {
            if oldValue != isToggled {
                owner?.markSemanticsDirty()
            }
        }
    }

    /// `true` to leave the child and everything inside it out of the semantics tree.
    public var isHidden: Bool {
        didSet {
            if oldValue != isHidden {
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
    public init(
        label: String?, role: SemanticsRole, onTap: (@MainActor () -> Void)?, hint: String? = nil, isHidden: Bool = false,
        value: String? = nil, isToggled: Bool? = nil
    ) {
        self.value = value
        self.isToggled = isToggled
        self.label = label
        self.role = role
        self.onTap = onTap
        self.hint = hint
        self.isHidden = isHidden
        super.init()
    }
}
