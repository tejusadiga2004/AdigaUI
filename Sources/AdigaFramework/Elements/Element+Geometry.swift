import AdigaFoundation

@MainActor
extension Element {
    /// The first render box at or below this element, or nil when there is none yet.
    public var firstRenderBox: RenderBox? {
        if let object = (self as? RenderObjectElement)?.renderObject as? RenderBox {
            return object
        }
        var found: RenderBox?
        visitChildren { child in
            if found == nil {
                found = child.firstRenderBox
            }
        }
        return found
    }

    /// Where this element's box sits in the window, as of the last layout, or nil before it has been laid out. Each
    /// box's offset in its parent is added up to the root, so a box inside a `Transform` is placed without the transform.
    public var globalFrame: Rect? {
        guard let box = firstRenderBox else { return nil }
        var x = 0.0
        var y = 0.0
        var node: RenderObject? = box
        while let current = node {
            if let parentData = current.parentData as? BoxParentData {
                x += parentData.offset.dx
                y += parentData.offset.dy
            }
            node = current.parent
        }
        return Rect.fromLTWH(x, y, box.size.width, box.size.height)
    }
}
