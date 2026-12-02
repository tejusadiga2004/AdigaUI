#if canImport(AppKit)
import AppKit
import AdigaFoundation
import AdigaPlatform

/// VoiceOver's view of one accessibility node (E18-S2). Its frame is in screen coordinates. Pressing it runs the
/// node's tap through `press`.
final class MacAccessibilityElement: NSAccessibilityElement {
    /// The framework's id for the node, passed back on a press.
    let nodeID: Int
    /// Runs the press for `nodeID`. Nil when the node cannot be pressed.
    private let press: (@MainActor (Int) -> Void)?

    init(nodeID: Int, press: (@MainActor (Int) -> Void)?) {
        self.nodeID = nodeID
        self.press = press
        super.init()
    }

    override func accessibilityPerformPress() -> Bool {
        guard let press else { return false }
        // Capture the plain id and closure, not `self`, for the main-actor block.
        let id = nodeID
        MainActor.assumeIsolated {
            press(id)
        }
        return true
    }
}

extension MacView {
    /// The VoiceOver element for `node` and, below it, for its children. `parent` is the element or view above it.
    func accessibilityElement(for node: AccessibilityNode, parent: Any) -> MacAccessibilityElement {
        var press: (@MainActor (Int) -> Void)?
        if node.isPressable {
            press = { @MainActor [weak self] id in
                self?.onAccessibilityPress?(id)
            }
        }
        let element = MacAccessibilityElement(nodeID: node.id, press: press)
        element.setAccessibilityRole(Self.accessibilityRole(for: node.role))
        element.setAccessibilityLabel(node.label)
        element.setAccessibilityHelp(node.hint)
        if let isOn = node.isOn {
            element.setAccessibilityValue(isOn ? 1 : 0)
        } else if let value = node.value {
            element.setAccessibilityValue(value)
        }
        if node.role == .switchControl {
            element.setAccessibilitySubrole(.switch)
        }
        element.setAccessibilityParent(parent)
        // The framework's rectangles are in this flipped view's coordinates, so convert to screen coordinates.
        let viewRect = NSRect(
            x: node.frame.left, y: node.frame.top,
            width: node.frame.right - node.frame.left, height: node.frame.bottom - node.frame.top)
        let screenRect = window?.convertToScreen(convert(viewRect, to: nil)) ?? viewRect
        element.setAccessibilityFrame(screenRect)
        element.setAccessibilityChildren(node.children.map { accessibilityElement(for: $0, parent: element) })
        return element
    }

    /// The AppKit role for a framework role.
    static func accessibilityRole(for role: AccessibilityNode.Role) -> NSAccessibility.Role {
        switch role {
        case .group: return .group
        case .staticText: return .staticText
        case .button: return .button
        case .checkBox, .switchControl: return .checkBox
        case .radioButton: return .radioButton
        case .slider: return .slider
        }
    }
}
#endif
