/// A long-lived, mutable instance of a widget in the element tree (Design §4.1, §4.3).
///
/// Lifecycle: `mount(parent:slot:)` → active ⇄ `update(_:)` / `rebuild()` → `unmount()`.
/// Subclasses override the `perform…` hooks. Reconciliation lives here (Design §4.4).
///
/// Not yet: deactivate and the inactive list, GlobalKey reinsertion, and `BuildOwner` dirty
/// tracking (E4-S2-T5, E5). `unmount()` runs immediately instead of at end of frame.
@MainActor
open class Element: BuildContext {
    /// The widget this element currently reflects.
    public private(set) var widget: any Widget

    /// The parent element, or `nil` at the root and after unmount.
    public private(set) weak var parent: Element?

    /// Position among the parent's children. `nil` for a single-child or root position.
    public private(set) var slot: Int?

    /// `true` from `mount` until `unmount`.
    public private(set) var mounted: Bool = false

    /// The build owner that schedules this element's rebuilds. Set at mount from the explicit
    /// `owner` argument or inherited from `parent`. `nil` for a root mounted without an owner.
    public private(set) weak var owner: BuildOwner?

    /// Distance from the root (the root is 0). Set at mount. Orders rebuilds parents first (Design §4.5).
    public private(set) var depth: Int = 0

    /// `true` from `markNeedsBuild()` until the element rebuilds or is updated by its parent.
    public private(set) var dirty: Bool = false

    /// Creates an unmounted element for `widget`.
    public init(_ widget: any Widget) {
        self.widget = widget
    }

    // MARK: Lifecycle

    /// Attaches this element under `parent` and builds its subtree.
    /// - Parameter owner: Build owner for a root element. Non-root elements inherit `parent.owner`.
    public final func mount(parent: Element?, slot: Int?, owner: BuildOwner? = nil) {
        precondition(!mounted, "Element mounted twice")
        self.parent = parent
        self.slot = slot
        self.owner = owner ?? parent?.owner
        self.depth = (parent?.depth ?? -1) + 1
        mounted = true
        performMount()
    }

    /// Replaces the configuring widget. `newWidget` must satisfy `canUpdate` with the current one.
    /// The update rebuilds this element through `performUpdate`, so it is no longer dirty.
    public final func update(_ newWidget: any Widget) {
        precondition(canUpdate(widget, newWidget), "update(_:) requires a compatible widget")
        let oldWidget = widget
        widget = newWidget
        dirty = false
        performUpdate(oldWidget: oldWidget)
    }

    /// Re-runs the element's own build step without a new widget. No-op when unmounted.
    public final func rebuild() {
        guard mounted else { return }
        dirty = false
        performRebuild()
    }

    /// Asks the build owner to rebuild this element in the next build phase.
    ///
    /// Repeated calls before the rebuild share one entry. No-op when unmounted, or when the element
    /// has no owner (a root mounted without one).
    public final func markNeedsBuild() {
        guard mounted, let owner, !dirty else { return }
        dirty = true
        owner.scheduleBuild(for: self)
    }

    /// Changes this element's slot and notifies the subclass.
    public final func updateSlot(_ newSlot: Int?) {
        guard slot != newSlot else { return }
        slot = newSlot
        performSlotChanged()
    }

    /// Detaches the subtree bottom-up, then the element itself.
    public final func unmount() {
        guard mounted else { return }
        visitChildren { $0.unmount() }
        performUnmount()
        mounted = false
        parent = nil
    }

    // MARK: BuildContext

    /// The render object of the nearest render-object ancestor, excluding this element.
    public final func findAncestorRenderObject() -> RenderObject? {
        var ancestor = parent
        while let element = ancestor {
            if let renderElement = element as? RenderObjectElement {
                return renderElement.renderObject
            }
            ancestor = element.parent
        }
        return nil
    }

    // MARK: Hooks for subclasses

    /// Calls `visitor` once for each mounted child element.
    open func visitChildren(_ visitor: (Element) -> Void) {}

    /// Builds the subtree after `mount` has set parent and slot.
    open func performMount() {}

    /// Reacts to a new widget after `update(_:)`.
    open func performUpdate(oldWidget: any Widget) {}

    /// The subclass's own rebuild step.
    open func performRebuild() {}

    /// Reacts to a slot change.
    open func performSlotChanged() {}

    /// Releases subclass resources. Children are already unmounted.
    open func performUnmount() {}

    // MARK: Reconciliation (Design §4.4)

    /// Reconciles one child. Returns the element that now holds `newWidget`, or `nil` if none.
    ///
    /// - A `nil` widget unmounts `child`.
    /// - A `nil` child inflates `newWidget`.
    /// - A matching widget updates `child` in place.
    /// - Otherwise `child` is unmounted and a new element is inflated.
    public final func updateChild(_ child: Element?, _ newWidget: (any Widget)?, slot: Int?) -> Element? {
        guard let newWidget else {
            child?.unmount()
            return nil
        }
        guard let child else {
            return inflate(newWidget, slot: slot)
        }
        if canUpdate(child.widget, newWidget) {
            return reconcile(child, newWidget, slot: slot)
        }
        child.unmount()
        return inflate(newWidget, slot: slot)
    }

    /// Reconciles an ordered list of children, matching by prefix, suffix, then key or position in the middle.
    ///
    /// Unmatched old children are unmounted. Each returned element has `slot` equal to its index.
    public final func updateChildren(_ oldChildren: [Element], with newWidgets: [any Widget]) -> [Element] {
        var result = [Element?](repeating: nil, count: newWidgets.count)
        var oldTop = 0
        var newTop = 0
        var oldBottom = oldChildren.count - 1
        var newBottom = newWidgets.count - 1

        // Sync matching children from the top.
        while oldTop <= oldBottom, newTop <= newBottom,
            canUpdate(oldChildren[oldTop].widget, newWidgets[newTop])
        {
            result[newTop] = reconcile(oldChildren[oldTop], newWidgets[newTop], slot: newTop)
            oldTop += 1
            newTop += 1
        }

        // Sync matching children from the bottom.
        while oldTop <= oldBottom, newTop <= newBottom,
            canUpdate(oldChildren[oldBottom].widget, newWidgets[newBottom])
        {
            result[newBottom] = reconcile(oldChildren[oldBottom], newWidgets[newBottom], slot: newBottom)
            oldBottom -= 1
            newBottom -= 1
        }

        if oldTop > oldBottom {
            // Only inserts remain.
            while newTop <= newBottom {
                result[newTop] = inflate(newWidgets[newTop], slot: newTop)
                newTop += 1
            }
        } else if newTop > newBottom {
            // Only removals remain.
            while oldTop <= oldBottom {
                oldChildren[oldTop].unmount()
                oldTop += 1
            }
        } else {
            reconcileMiddle(
                oldChildren, oldTop...oldBottom, newWidgets, newTop...newBottom, into: &result)
        }

        return result.compactMap { $0 }
    }

    /// Matches the unsynced middle by key, then unkeyed children by order. Unmatched old children are unmounted.
    private func reconcileMiddle(
        _ oldChildren: [Element],
        _ oldRange: ClosedRange<Int>,
        _ newWidgets: [any Widget],
        _ newRange: ClosedRange<Int>,
        into result: inout [Element?]
    ) {
        var keyed: [Key: Int] = [:]
        for index in oldRange {
            if let key = oldChildren[index].widget.key, keyed[key] == nil {
                keyed[key] = index
            }
        }

        var consumed = [Bool](repeating: false, count: oldChildren.count)
        var unkeyedCursor = oldRange.lowerBound

        for newIndex in newRange {
            let newWidget = newWidgets[newIndex]
            var match: Int?

            if let key = newWidget.key {
                if let oldIndex = keyed[key], !consumed[oldIndex],
                    canUpdate(oldChildren[oldIndex].widget, newWidget)
                {
                    match = oldIndex
                }
            } else {
                var candidate = unkeyedCursor
                while candidate <= oldRange.upperBound {
                    if !consumed[candidate], oldChildren[candidate].widget.key == nil,
                        canUpdate(oldChildren[candidate].widget, newWidget)
                    {
                        match = candidate
                        break
                    }
                    candidate += 1
                }
                if let match {
                    unkeyedCursor = match + 1
                }
            }

            if let match {
                consumed[match] = true
                result[newIndex] = reconcile(oldChildren[match], newWidget, slot: newIndex)
            } else {
                result[newIndex] = inflate(newWidget, slot: newIndex)
            }
        }

        for oldIndex in oldRange where !consumed[oldIndex] {
            oldChildren[oldIndex].unmount()
        }
    }

    /// Updates `child` to `newWidget`. Caller must have checked `canUpdate`.
    private func reconcile(_ child: Element, _ newWidget: any Widget, slot: Int?) -> Element {
        child.updateSlot(slot)
        child.update(newWidget)
        return child
    }

    /// Creates and mounts an element for `widget` as a child of `self`.
    public final func inflate(_ widget: any Widget, slot: Int?) -> Element {
        let element = widget.createElement()
        element.mount(parent: self, slot: slot)
        return element
    }
}
