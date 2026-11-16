/// A widget that writes layout data onto its child's render object (Flutter's ParentDataWidget). It draws nothing.
/// `Expanded`, `Flexible`, `Spacer` and `Positioned` use it.
@MainActor
public protocol ParentDataWidget: ProxyWidget {
    /// Writes this widget's data onto `renderObject`, the child's render object, and asks its container to lay out again.
    ///
    /// The framework calls this when the element mounts, when it updates with different parent data, when the child's
    /// render object gets new parent data (for example after a rebuild that replaces it), and when the child is
    /// reactivated under a new parent. It may run with a detached render object, so it must tolerate one.
    func applyParentData(_ renderObject: RenderObject)

    /// Whether `other` would write the same parent data. Return `true` only if `applyParentData(_:)` run with `other`
    /// would leave the render object in the same state as this widget does. An update that returns `true` skips the
    /// write, so a wrong `true` leaves stale data. Check `other` as your own type first. The default is `false`.
    func hasSameParentData(as other: any ParentDataWidget) -> Bool
}

extension ParentDataWidget {
    /// Creates a `ParentDataElement`.
    public func createElement() -> Element {
        ParentDataElement(self)
    }

    /// Default: unknown, so the write always runs.
    public func hasSameParentData(as other: any ParentDataWidget) -> Bool {
        false
    }
}

/// Element for a `ParentDataWidget`. After its child mounts or updates, it applies the widget's data to the child's
/// first render object (E9-S1).
@MainActor
open class ParentDataElement: ProxyElement {
    /// The parent data object this element wrote last. A rebuild that leaves the object and its data alone skips the write.
    private var appliedData: ParentData?

    public override func performMount() {
        super.performMount()
        refreshParentData(force: true)
    }

    public override func performUpdate(oldWidget: any Widget) {
        super.performUpdate(oldWidget: oldWidget)
        // An update whose parent data is unchanged leaves the write to the identity check, so the container is not
        // relaid out for nothing.
        var unchanged = false
        if let current = widget as? any ParentDataWidget, let previous = oldWidget as? any ParentDataWidget {
            unchanged = current.hasSameParentData(as: previous)
        }
        refreshParentData(force: !unchanged)
    }

    /// Writes this widget's data onto the child's render object. Without `force`, the write is skipped while the object
    /// still carries the data written last time, so a rebuild does not relayout the container for nothing.
    func refreshParentData(force: Bool = false) {
        guard let widget = widget as? any ParentDataWidget, let child,
            let object = firstRenderObject(of: child)
        else { return }
        if !force, let data = object.parentData, data === appliedData {
            return
        }
        widget.applyParentData(object)
        appliedData = object.parentData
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
