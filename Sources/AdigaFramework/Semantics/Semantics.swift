import AdigaFoundation

/// Gives its child a label, a role and a tap action for screen readers (Flutter's Semantics, M3 subset). It does not
/// change how the child looks or where it is. Screen readers see the tree that `PipelineOwner` builds each frame.
///
/// The tap runs when a screen reader presses the node. It does not replace the gesture on the child, so pointer
/// taps still go through `GestureDetector`.
public struct Semantics: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The label a screen reader speaks.
    public var label: String?
    /// The role a screen reader announces.
    public var role: SemanticsRole
    /// Runs when a screen reader presses the node.
    public var onTap: (@MainActor () -> Void)?
    /// A hint a screen reader speaks after the label.
    public var hint: String?
    /// `true` to leave the child and everything inside it out of the semantics tree.
    public var isHidden: Bool
    /// The child.
    public var child: (any Widget)?

    /// Creates a semantic box around `child`.
    public init(
        key: Key? = nil,
        label: String? = nil,
        role: SemanticsRole = .none,
        onTap: (@MainActor () -> Void)? = nil,
        hint: String? = nil,
        isHidden: Bool = false,
        child: (any Widget)? = nil
    ) {
        self.key = key
        self.label = label
        self.role = role
        self.onTap = onTap
        self.hint = hint
        self.isHidden = isHidden
        self.child = child
    }

    /// Creates a `RenderSemantics` with this label, role, action, hint and visibility.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderSemantics(label: label, role: role, onTap: onTap, hint: hint, isHidden: isHidden)
    }

    /// Pushes the label, role, action, hint and visibility into an existing `RenderSemantics`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let box = renderObject as? RenderSemantics else { return }
        box.label = label
        box.role = role
        box.onTap = onTap
        box.hint = hint
        box.isHidden = isHidden
    }
}
