/// One `name: value` pair in a diagnostics dump.
public struct DiagnosticsProperty: Hashable, Sendable {
    public let name: String
    public let value: String

    public init(name: String, value: String) {
        self.name = name
        self.value = value
    }
}

/// A node in a diagnostic tree, rendered as indented text for debugging and golden inspection.
public struct DiagnosticsNode: Hashable, Sendable {
    public var name: String
    public var properties: [DiagnosticsProperty]
    public var children: [DiagnosticsNode]

    public init(name: String, properties: [DiagnosticsProperty] = [], children: [DiagnosticsNode] = []) {
        self.name = name
        self.properties = properties
        self.children = children
    }

    /// Two-space indented tree dump, e.g. `Rect(left: 0.0, top: 0.0)`.
    public func render(indent: Int = 0) -> String {
        let pad = String(repeating: "  ", count: indent)
        let props = properties.map { "\($0.name): \($0.value)" }.joined(separator: ", ")
        var lines = [pad + name + (props.isEmpty ? "" : "(\(props))")]
        for child in children {
            lines.append(child.render(indent: indent + 1))
        }
        return lines.joined(separator: "\n")
    }
}

/// Types that can describe themselves for debugging.
public protocol Diagnosticable {
    func diagnosticsNode() -> DiagnosticsNode
}
