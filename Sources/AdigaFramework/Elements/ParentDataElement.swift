/// A widget that writes layout data onto its child's render object (Flutter's ParentDataWidget). It draws nothing.
/// `Expanded`, `Flexible`, `Spacer` and `Positioned` use it.
@MainActor
public protocol ParentDataWidget: ProxyWidget {
    /// Writes this widget's data onto `renderObject`, the child's render object, and asks its container to lay out again.
    func applyParentData(_ renderObject: RenderObject)
}

extension ParentDataWidget {
    /// Creates a `ParentDataElement`.
    public func createElement() -> Element {
        ParentDataElement(self)
    }
}

/// Element for a `ParentDataWidget`. After its child mounts or updates, it applies the widget's data to the child's
/// first render object (E9-S1).
@MainActor
open class ParentDataElement: ProxyElement {
    public override func performMount() {
        super.performMount()
        applyParentData()
    }

    public override func performUpdate(oldWidget: any Widget) {
        super.performUpdate(oldWidget: oldWidget)
        applyParentData()
    }

    private func applyParentData() {
        guard let widget = widget as? any ParentDataWidget, let child,
            let object = firstRenderObject(of: child)
        else { return }
        widget.applyParentData(object)
    }

    /// The render object of `element`, or of its first descendant that has one.
    private func firstRenderObject(of element: Element) -> RenderObject? {
        if let renderElement = element as? RenderObjectElement {
            return renderElement.renderObject
        }
        var found: RenderObject?
        element.visitChildren { child in
            if found == nil {
                found = firstRenderObject(of: child)
            }
        }
        return found
    }
}
