// The Swift side of the Windows accessibility tree (E18 on Windows): flattens the framework's `AccessibilityNode` tree into
// the form the UI Automation provider takes (`CWin32UIA`). Pure value code, so it can be tested without a window.
// Windows only; the file compiles to nothing elsewhere.

#if os(Windows)
import AdigaPlatform
import CWin32UIA

/// One node of the flat tree, before its strings are packed into the shared text buffer.
struct Win32AccessibilityRecord: Equatable, Sendable {
    let id: Int32
    let role: Int32
    let pressable: Bool
    let label: String
    let hint: String
    let x: Double
    let y: Double
    let width: Double
    let height: Double
    var children: [Int32]
}

/// The tree in the layout the C provider reads: node records, one UTF-16 text buffer and one child-index buffer.
struct Win32AccessibilityBuffers {
    var nodes: [adiga_uia_node]
    var text: [UInt16]
    var children: [Int32]
}

enum Win32Accessibility {
    /// The role numbers `CWin32UIA` expects: 0 group (Pane), 1 static text (Text), 2 button (Button).
    static func roleNumber(_ role: AccessibilityNode.Role) -> Int32 {
        switch role {
        case .group: return 0
        case .staticText: return 1
        // CWin32UIA has no control types for these yet, so they are announced as buttons. Their on/off state and value
        // are not sent to UI Automation.
        case .button, .checkBox, .radioButton, .switchControl, .slider: return 2
        }
    }

    /// The tree in depth-first order, with the root at index 0 and each node's children as indices into the array.
    static func flatten(_ root: AccessibilityNode) -> [Win32AccessibilityRecord] {
        var records: [Win32AccessibilityRecord] = []
        func visit(_ node: AccessibilityNode) {
            let index = records.count
            records.append(
                Win32AccessibilityRecord(
                    id: Int32(truncatingIfNeeded: node.id),
                    role: roleNumber(node.role),
                    pressable: node.isPressable,
                    label: node.label ?? "",
                    hint: node.hint ?? "",
                    x: node.frame.left,
                    y: node.frame.top,
                    width: node.frame.right - node.frame.left,
                    height: node.frame.bottom - node.frame.top,
                    children: []))
            var childIndices: [Int32] = []
            for child in node.children {
                childIndices.append(Int32(records.count))
                visit(child)
            }
            records[index].children = childIndices
        }
        visit(root)
        return records
    }

    /// Packs the records into the provider's buffers. Each node names its slices of the text and child buffers.
    static func pack(_ records: [Win32AccessibilityRecord]) -> Win32AccessibilityBuffers {
        var text: [UInt16] = []
        var children: [Int32] = []
        var nodes: [adiga_uia_node] = []
        for record in records {
            let nameOffset = text.count
            let name = Array(record.label.utf16)
            text.append(contentsOf: name)
            let helpOffset = text.count
            let help = Array(record.hint.utf16)
            text.append(contentsOf: help)
            let childOffset = children.count
            children.append(contentsOf: record.children)
            nodes.append(
                adiga_uia_node(
                    id: record.id,
                    role: record.role,
                    pressable: record.pressable ? 1 : 0,
                    name_offset: Int32(nameOffset),
                    name_length: Int32(name.count),
                    help_offset: Int32(helpOffset),
                    help_length: Int32(help.count),
                    x: record.x,
                    y: record.y,
                    width: record.width,
                    height: record.height,
                    child_offset: Int32(childOffset),
                    child_count: Int32(record.children.count)))
        }
        return Win32AccessibilityBuffers(nodes: nodes, text: text, children: children)
    }
}
#endif
