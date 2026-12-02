import AdigaFoundation

/// One element a screen reader sees, in window coordinates: logical points, origin at the top left (E18-S2).
public struct AccessibilityNode: Hashable, Sendable {
    /// How the element is announced.
    public enum Role: Hashable, Sendable {
        /// A container with no role of its own.
        case group
        /// Text the user can read.
        case staticText
        /// A control that is pressed.
        case button
        /// A box that is checked or unchecked.
        case checkBox
        /// One choice in a group.
        case radioButton
        /// A switch that is on or off.
        case switchControl
        /// A control that picks a value in a range.
        case slider
    }

    /// Identifies the element when a screen reader presses it, so the framework can find the action.
    public let id: Int
    /// The element's role.
    public let role: Role
    /// The label a screen reader speaks, or nil.
    public let label: String?
    /// Where the element sits, in window coordinates.
    public let frame: Rect
    /// The elements inside this one.
    public let children: [AccessibilityNode]
    /// `true` when a screen reader can press the element.
    public let isPressable: Bool
    /// A hint a screen reader speaks after the label, or nil.
    public let hint: String?
    /// The current value a screen reader speaks, or nil.
    public let value: String?
    /// Whether a check box, radio button or switch is on, or nil when the element has no on/off state.
    public let isOn: Bool?

    /// Creates an accessibility node.
    public init(
        id: Int, role: Role, label: String?, frame: Rect, children: [AccessibilityNode], isPressable: Bool,
        hint: String? = nil, value: String? = nil, isOn: Bool? = nil
    ) {
        self.value = value
        self.isOn = isOn
        self.hint = hint
        self.id = id
        self.role = role
        self.label = label
        self.frame = frame
        self.children = children
        self.isPressable = isPressable
    }
}

/// A host that publishes the accessibility tree to the platform's screen reader API (VoiceOver on macOS). Hosts
/// that have no such API do not conform. Main thread only.
@MainActor
public protocol AccessibilitySink: AnyObject {
    /// Replaces the published tree. Nil clears it.
    func setAccessibilityTree(_ root: AccessibilityNode?)

    /// Called with the id of an element that a screen reader pressed. The framework sets it.
    var onAccessibilityPress: (@MainActor (Int) -> Void)? { get set }
}
