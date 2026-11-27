import AdigaFoundation

/// Text dumps of the live element and render trees (E19-S3). Read-only: it changes nothing, so call it between frames.
///
/// The element tree shows each widget's type, depth, key, and render object. The render tree shows each render
/// object's type, offset, size, and whether it still needs layout or paint.
@MainActor
public enum Inspector {
    /// The element tree below `root`, or nil without a root.
    public static func elementTree(_ root: Element?) -> DiagnosticsNode? {
        guard let root else { return nil }
        return elementNode(root)
    }

    /// The render tree below `root`, or nil without a root.
    public static func renderTree(_ root: RenderObject?) -> DiagnosticsNode? {
        guard let root else { return nil }
        return renderNode(root)
    }

    private static func elementNode(_ element: Element) -> DiagnosticsNode {
        var properties = [DiagnosticsProperty(name: "depth", value: "\(element.depth)")]
        if let key = element.widget.key {
            properties.append(DiagnosticsProperty(name: "key", value: "\(key)"))
        }
        if element.deactivated {
            properties.append(DiagnosticsProperty(name: "deactivated", value: "true"))
        }
        if let renderObject = (element as? RenderObjectElement)?.renderObject {
            properties.append(DiagnosticsProperty(name: "renderObject", value: String(describing: type(of: renderObject))))
        }
        var children: [DiagnosticsNode] = []
        element.visitChildren { child in
            children.append(elementNode(child))
        }
        return DiagnosticsNode(
            name: String(describing: type(of: element.widget)), properties: properties, children: children)
    }

    private static func renderNode(_ object: RenderObject) -> DiagnosticsNode {
        var properties: [DiagnosticsProperty] = []
        if let box = object as? RenderBox {
            let offset = (object.parentData as? BoxParentData)?.offset ?? .zero
            properties.append(DiagnosticsProperty(name: "offset", value: "\(offset)"))
            properties.append(DiagnosticsProperty(name: "size", value: "\(box.size)"))
        }
        properties.append(DiagnosticsProperty(name: "needsLayout", value: "\(object.needsLayout)"))
        properties.append(DiagnosticsProperty(name: "needsPaint", value: "\(object.needsPaint)"))
        var children: [DiagnosticsNode] = []
        object.visitChildren { child in
            children.append(renderNode(child))
        }
        return DiagnosticsNode(name: String(describing: type(of: object)), properties: properties, children: children)
    }
}
