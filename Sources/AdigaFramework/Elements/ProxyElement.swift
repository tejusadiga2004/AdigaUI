/// Element for a `ProxyWidget`: it holds one child and passes its widget's data down (Flutter's ProxyElement).
/// Its child is reconciled like any single child, with a `nil` slot.
@MainActor
open class ProxyElement: Element {
    /// The element for the child widget, or `nil` when the widget has none.
    public private(set) var child: Element?

    public override func visitChildren(_ visitor: (Element) -> Void) {
        if let child {
            visitor(child)
        }
    }

    public override func performMount() {
        child = updateChild(child, currentChildWidget(), slot: nil)
    }

    public override func performUpdate(oldWidget: any Widget) {
        child = updateChild(child, currentChildWidget(), slot: nil)
        reapplyParentDataAbove()
    }

    override func forgetChild(_ removed: Element) {
        if child === removed {
            child = nil
        }
    }

    public override func performRebuild() {
        child = updateChild(child, currentChildWidget(), slot: nil)
        reapplyParentDataAbove()
    }

    public override func performUnmount() {
        child = nil
    }

    /// The child widget of the current widget.
    private func currentChildWidget() -> (any Widget)? {
        guard let proxy = widget as? any ProxyWidget else {
            preconditionFailure("ProxyElement requires a ProxyWidget")
        }
        return proxy.child
    }
}

/// Element for an `InheritedWidget`. It records the elements that depend on it and marks them for rebuild
/// when a new widget reports a change (Flutter's InheritedElement, E4-S3-T2).
@MainActor
open class InheritedElement: ProxyElement {
    private var dependents: [WeakElement] = []

    private struct WeakElement {
        weak var element: Element?
    }

    /// Registers `dependent` to rebuild when this widget changes. Each element is added once.
    func addDependent(_ dependent: Element) {
        dependents.removeAll { $0.element == nil }
        guard !dependents.contains(where: { $0.element === dependent }) else { return }
        dependents.append(WeakElement(element: dependent))
    }

    public override func performUpdate(oldWidget: any Widget) {
        if let current = widget as? any InheritedWidget,
            let previous = oldWidget as? any InheritedWidget,
            current.updateShouldNotify(previous)
        {
            notifyDependents()
        }
        super.performUpdate(oldWidget: oldWidget)
    }

    public override func performUnmount() {
        dependents.removeAll()
        super.performUnmount()
    }

    /// Marks each live dependent for rebuild and drops the dead ones.
    private func notifyDependents() {
        dependents.removeAll { $0.element == nil }
        for entry in dependents {
            entry.element?.markNeedsBuild()
        }
    }
}
