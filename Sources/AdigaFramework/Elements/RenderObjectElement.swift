/// Base element for a `RenderObjectWidget`. Creates and owns one `RenderObject` (Design §4.3, §5.1).
///
/// On mount, the element creates the render object, attaches it to the nearest render-object
/// ancestor, and reconciles its children. On update, it calls `updateRenderObject` and reconciles
/// its children. On unmount, it detaches the render object.
///
/// A slot change moves the render object within its container (`moveChild`). Unmount removes it (`removeChild`).
@MainActor
open class RenderObjectElement: Element {
    /// The render object this element created on mount. `nil` before mount.
    public private(set) var renderObject: RenderObject?

    public override func performMount() {
        guard let renderWidget = widget as? any RenderObjectWidget else {
            preconditionFailure("RenderObjectElement requires a RenderObjectWidget")
        }
        let object = renderWidget.createRenderObject(context: self)
        renderObject = object
        attachRenderObject(object)
        reconcileChildren()
    }

    public override func performUpdate(oldWidget: any Widget) {
        guard let renderWidget = widget as? any RenderObjectWidget, let object = renderObject else {
            preconditionFailure("RenderObjectElement updated before mount or with a non-render widget")
        }
        renderWidget.updateRenderObject(context: self, renderObject: object)
        reconcileChildren()
    }

    public override func performUnmount() {
        if let object = renderObject {
            detachRenderObject(object)
        }
        renderObject = nil
    }

    public override func performDeactivate() {
        if let object = renderObject {
            detachRenderObject(object)
            // The data belonged to the old container. The next container writes its own when the object is inserted.
            object.parentData = nil
        }
    }

    public override func performActivate() {
        if let object = renderObject {
            attachRenderObject(object)
        }
    }

    public override func performSlotChanged() {
        guard let object = renderObject, let container = object.parent else { return }
        container.moveChild(object, to: insertionIndex())
    }

    /// Reconciles this element's children against the widget's current child list. Default: no children.
    open func reconcileChildren() {}

    /// Inserts `object` into the nearest render-object ancestor, at this element's slot index (0 when there is no slot).
    private func attachRenderObject(_ object: RenderObject) {
        findAncestorRenderObject()?.insertChild(object, at: insertionIndex())
    }

    /// The index for the attached render object, counted in render children. The index is the number of render objects
    /// that the container's earlier children produce, found by walking up through non-render elements. A slot is an
    /// element index, so it is used only while the chain's top is not yet listed in the container (during a reconcile).
    /// The container reorders its children when it finishes reconciling.
    private func insertionIndex() -> Int {
        var element: Element = self
        while let parent = element.parent {
            if let container = parent as? MultiChildRenderObjectElement {
                return container.renderIndex(of: element) ?? element.slot ?? 0
            }
            if parent is RenderObjectElement {
                return 0
            }
            element = parent
        }
        return 0
    }

    /// Removes `object` from its container render object.
    private func detachRenderObject(_ object: RenderObject) {
        object.parent?.removeChild(object)
    }
}

/// Render-object element with no children (Design §4.3, E4-S4-T1).
@MainActor
open class LeafRenderObjectElement: RenderObjectElement {}

/// Render-object element with at most one child (E4-S4-T2).
@MainActor
open class SingleChildRenderObjectElement: RenderObjectElement {
    /// The element for the single child, or `nil` if the widget has none.
    public private(set) var child: Element?

    public override func visitChildren(_ visitor: (Element) -> Void) {
        if let child {
            visitor(child)
        }
    }

    override func forgetChild(_ removed: Element) {
        if child === removed {
            child = nil
        }
    }

    public override func reconcileChildren() {
        guard let widget = widget as? any SingleChildRenderObjectWidget else {
            preconditionFailure("SingleChildRenderObjectElement requires a SingleChildRenderObjectWidget")
        }
        child = updateChild(child, widget.child, slot: nil)
    }

    public override func performUnmount() {
        child = nil
        super.performUnmount()
    }
}

/// Render-object element with an ordered list of children (E4-S4-T3, E4-S4-T4).
@MainActor
open class MultiChildRenderObjectElement: RenderObjectElement {
    /// Child elements in widget order. Each element's `slot` equals its index.
    public private(set) var children: [Element] = []

    override func forgetChild(_ removed: Element) {
        children.removeAll { $0 === removed }
    }

    public override func visitChildren(_ visitor: (Element) -> Void) {
        for child in children {
            visitor(child)
        }
    }

    public override func reconcileChildren() {
        guard let widget = widget as? any MultiChildRenderObjectWidget else {
            preconditionFailure("MultiChildRenderObjectElement requires a MultiChildRenderObjectWidget")
        }
        children = updateChildren(children, with: widget.children)
        syncRenderOrder()
    }

    /// The render index at which `element`'s render objects start: the number of render objects that the children before
    /// `element` produce. `nil` when `element` is not in `children`, such as during a reconcile that has not assigned it yet.
    func renderIndex(of element: Element) -> Int? {
        var index = 0
        for child in children {
            if child === element {
                return index
            }
            var objects: [RenderObject] = []
            collectRenderObjects(child, into: &objects)
            index += objects.count
        }
        return nil
    }

    /// Puts this element's render children in the same order as `children`, after reconciliation.
    private func syncRenderOrder() {
        guard let container = renderObject else { return }
        var desired: [RenderObject] = []
        for child in children {
            collectRenderObjects(child, into: &desired)
        }
        container.reorderChildren(desired)
    }

    /// Appends the topmost render objects under `element`, skipping through non-render elements.
    private func collectRenderObjects(_ element: Element, into objects: inout [RenderObject]) {
        if let renderElement = element as? RenderObjectElement {
            if let object = renderElement.renderObject {
                objects.append(object)
            }
            return
        }
        element.visitChildren { child in
            collectRenderObjects(child, into: &objects)
        }
    }

    public override func performUnmount() {
        children = []
        super.performUnmount()
    }
}
