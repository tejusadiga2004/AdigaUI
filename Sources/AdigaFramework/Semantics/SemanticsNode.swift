import AdigaFoundation

/// What a screen reader is told about one element: its role, label and where it sits (E18-S1).
public enum SemanticsRole: Hashable, Sendable {
    /// No role. Groups and layout boxes that only hold other nodes.
    case none
    /// Text the user can read.
    case text
    /// A control that is pressed.
    case button
    /// A box that is checked or unchecked. Give it `toggled`.
    case checkbox
    /// One choice in a group, selected or not. Give it `toggled`.
    case radio
    /// A switch that is on or off. Give it `toggled`.
    case toggle
    /// A control that picks a value in a range. Give it `value`.
    case slider
}

/// One node of the semantics tree. The tree mirrors the render tree's semantic boxes, with rectangles in the
/// coordinates of the root. The root is always a node with no label, sized to the window.
public struct SemanticsNode {
    /// Where the node sits, in root coordinates.
    public let rect: Rect
    /// The label a screen reader speaks, or nil.
    public let label: String?
    /// The node's role.
    public let role: SemanticsRole
    /// The nodes inside this one, in paint order.
    public let children: [SemanticsNode]
    /// Runs the node's tap when a screen reader presses it, or nil when the node has no tap.
    public let performTap: (@MainActor () -> Void)?
    /// A hint a screen reader speaks after the label, or nil.
    public let hint: String?
    /// The current value a screen reader speaks, such as "50%", or nil.
    public let value: String?
    /// Whether a checkbox, radio or switch is on, or nil when the node has no on/off state.
    public let isToggled: Bool?

    /// `true` when the node can be pressed.
    public var isTappable: Bool { performTap != nil }

    /// Creates a node.
    public init(
        rect: Rect,
        label: String?,
        role: SemanticsRole,
        children: [SemanticsNode],
        performTap: (@MainActor () -> Void)?,
        hint: String? = nil,
        value: String? = nil,
        isToggled: Bool? = nil
    ) {
        self.value = value
        self.isToggled = isToggled
        self.hint = hint
        self.rect = rect
        self.label = label
        self.role = role
        self.children = children
        self.performTap = performTap
    }
}
