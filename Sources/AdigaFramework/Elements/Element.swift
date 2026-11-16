/// A long-lived, mutable instance of a widget in the element tree (Design §4.1, §4.3).
///
/// Lifecycle: `mount(parent:slot:)` → active ⇄ `update(_:)` / `rebuild()` → `unmount()`.
/// Subclasses override the `perform…` hooks. Reconciliation lives here (Design §4.4).
///
/// An element whose widget has a global key is deactivated instead of unmounted when its parent drops it. The
/// build owner keeps it for the rest of the build scope, so a parent can reinsert it. Otherwise `unmount()` runs
/// at once. Deactivated elements keep their state; `BuildOwner.finalizeTree()` unmounts the ones never reinserted.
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

    /// `true` while the element waits in the build owner's inactive list (see the type comment).
    /// A deactivated element is still `mounted`, but it has no parent and its render object is out of the tree.
    public private(set) var deactivated: Bool = false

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
        if let key = widget.key, key.isGlobal {
            self.owner?.register(self, key: key)
        }
        performMount()
    }

    /// Moves a deactivated element under `parent`. Its render object rejoins the tree in `performActivate()`.
    /// Its state is kept. The caller updates it with `update(_:)` right after.
    final func activate(parent: Element, slot: Int?) {
        precondition(deactivated, "activate(parent:slot:) requires a deactivated element")
        self.parent = parent
        self.slot = slot
        self.owner = parent.owner
        setDepth((parent.depth) + 1)
        deactivated = false
        setGlobalRegistration(true)
        performActivate()
        if !(self is RenderObjectElement) {
            forEachTopmostRenderElement { $0.performActivate() }
        }
        reapplyParentDataAbove()
    }

    /// Takes this element out of the tree and keeps it in the build owner's inactive list. Its subtree's global
    /// keys are unregistered too, so `BuildOwner.element(for:)` never returns an element outside the tree.
    final func deactivate() {
        guard mounted, !deactivated else { return }
        setGlobalRegistration(false)
        deactivated = true
        dirty = false
        parent = nil
        performDeactivate()
        if !(self is RenderObjectElement) {
            forEachTopmostRenderElement { $0.performDeactivate() }
        }
    }

    /// Sets this subtree's depth. Used when an element moves to another parent.
    private func setDepth(_ newDepth: Int) {
        depth = newDepth
        visitChildren { $0.setDepth(newDepth + 1) }
    }

    /// Registers or unregisters the global keys in this subtree with the build owner.
    private func setGlobalRegistration(_ registered: Bool) {
        if let key = widget.key, key.isGlobal, let owner {
            if registered {
                owner.register(self, key: key)
            } else {
                owner.unregister(self, key: key)
            }
        }
        visitChildren { $0.setGlobalRegistration(registered) }
    }

    /// `true` when this element, or an ancestor, is deactivated. Such an element is outside the tree.
    private var isDetached: Bool {
        var current: Element? = self
        while let element = current {
            if element.deactivated {
                return true
            }
            current = element.parent
        }
        return false
    }

    /// Calls `body` on each topmost render-object element below this element. Elements deactivated on their own are
    /// skipped, because the build owner moves them together with their render objects.
    final func forEachTopmostRenderElement(_ body: (RenderObjectElement) -> Void) {
        visitChildren { child in
            guard !child.deactivated else { return }
            if let renderElement = child as? RenderObjectElement {
                body(renderElement)
            } else {
                child.forEachTopmostRenderElement(body)
            }
        }
    }

    /// Drops `child` from this element's child list without unmounting it. Used when a global key moves the child to
    /// another parent. Elements that keep child lists override this.
    func forgetChild(_ child: Element) {}

    /// Reapplies parent data from the nearest `ParentDataElement` above this element, when no render object is between.
    final func reapplyParentDataAbove() {
        var current = parent
        while let element = current, !(element is RenderObjectElement) {
            if let parentData = element as? ParentDataElement {
                parentData.refreshParentData()
                return
            }
            current = element.parent
        }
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
        guard mounted, !isDetached else { return }
        dirty = false
        performRebuild()
    }

    /// Asks the build owner to rebuild this element in the next build phase.
    ///
    /// Repeated calls before the rebuild share one entry. No-op when unmounted, or when the element
    /// has no owner (a root mounted without one).
    public final func markNeedsBuild() {
        guard mounted, !isDetached, let owner, !dirty else { return }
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
        if let key = widget.key, key.isGlobal {
            owner?.unregister(self, key: key)
        }
        // A global-key descendant that was deactivated on its own stays in the inactive list. It is not unmounted here.
        // A child a global key moved to another parent is no longer ours to unmount, even though this list may still hold it.
        visitChildren { child in
            if child.parent === self, !child.deactivated {
                child.unmount()
            }
        }
        performUnmount()
        mounted = false
        deactivated = false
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

    /// Takes the render object out of the tree. Called when the element is deactivated.
    open func performDeactivate() {}

    /// Puts the render object back into the tree under the new parent. Called after `activate(parent:slot:)`.
    open func performActivate() {}

    // MARK: Reconciliation (Design §4.4)

    /// Reconciles one child. Returns the element that now holds `newWidget`, or `nil` if none.
    ///
    /// - A `nil` widget unmounts `child`.
    /// - A `nil` child inflates `newWidget`.
    /// - A matching widget updates `child` in place.
    /// - Otherwise `child` is unmounted and a new element is inflated.
    public final func updateChild(_ child: Element?, _ newWidget: (any Widget)?, slot: Int?) -> Element? {
        guard let newWidget else {
            if let child { discard(child) }
            return nil
        }
        guard let child else {
            return inflate(newWidget, slot: slot)
        }
        if canUpdate(child.widget, newWidget) {
            return reconcile(child, newWidget, slot: slot)
        }
        discard(child)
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
                discard(oldChildren[oldTop])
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
            discard(oldChildren[oldIndex])
        }
    }

    /// Updates `child` to `newWidget`. Caller must have checked `canUpdate`.
    private func reconcile(_ child: Element, _ newWidget: any Widget, slot: Int?) -> Element {
        // A global-key element may have moved to another parent during this reconcile. Inflate instead of updating it.
        guard child.parent === self else { return inflate(newWidget, slot: slot) }
        child.updateSlot(slot)
        child.update(newWidget)
        return child
    }

    /// Creates and mounts an element for `widget` as a child of `self`. A global key reuses a deactivated element
    /// with a matching widget, so its state survives the move.
    public final func inflate(_ widget: any Widget, slot: Int?) -> Element {
        if let key = widget.key, key.isGlobal, let owner {
            stealActiveGlobalElement(key, owner: owner)
        }
        if let key = widget.key, key.isGlobal, let owner, let reused = owner.takeInactive(key: key, matching: widget) {
            reused.activate(parent: self, slot: slot)
            reused.update(widget)
            return reused
        }
        let element = widget.createElement()
        element.mount(parent: self, slot: slot)
        return element
    }

    /// Removes `element` from this parent. A global-key element is deactivated for the rest of the build scope.
    /// Any other element is unmounted now, after the global-key elements inside it are deactivated, so that they
    /// can still be reinserted elsewhere.
    private func discard(_ element: Element) {
        // A stale snapshot may still list an element that a global key moved elsewhere. Only remove our own children.
        guard element.parent === self else { return }
        // Global-key descendants are deactivated on both branches. Otherwise a global-key element nested under a
        // dropped global-key ancestor stays mounted, and a reinsertion in the same build scope creates a new element.
        if let owner {
            deactivateGlobalDescendants(of: element, owner: owner)
        }
        if let key = element.widget.key, key.isGlobal, let owner {
            owner.deactivate(element, key: key)
        } else {
            element.unmount()
        }
    }

    /// A global key can move its element from a parent that is still active. Drop that element from the old parent
    /// and deactivate it, so this inflate reuses it. Without this, a reverse-order move creates a new element and loses
    /// state. An ancestor of `self` is never moved, because that would create a cycle.
    private func stealActiveGlobalElement(_ key: Key, owner: BuildOwner) {
        guard let active = owner.element(for: key), !active.deactivated, let old = active.parent, old !== self else {
            return
        }
        var ancestor: Element? = self
        while let element = ancestor {
            if element === active { return }
            ancestor = element.parent
        }
        old.forgetChild(active)
        // Nested global keys are deactivated first, as on the discard path, so a same-scope reinsert finds them.
        deactivateGlobalDescendants(of: active, owner: owner)
        owner.deactivate(active, key: key)
    }

    /// Deactivates every global-key element below `element`, nested ones first. Deactivating a global key unregisters
    /// its whole subtree, so a nested global key must already be in the inactive list when its ancestor is deactivated.
    /// It does not touch `element` itself.
    private func deactivateGlobalDescendants(of element: Element, owner: BuildOwner) {
        element.visitChildren { child in
            deactivateGlobalDescendants(of: child, owner: owner)
            if let key = child.widget.key, key.isGlobal {
                owner.deactivate(child, key: key)
            }
        }
    }

    // MARK: Ancestor lookup and inherited data

    /// The nearest ancestor element that satisfies `predicate`, or `nil`. Excludes this element.
    public final func findAncestorElement(where predicate: (Element) -> Bool) -> Element? {
        var ancestor = parent
        while let element = ancestor {
            if predicate(element) {
                return element
            }
            ancestor = element.parent
        }
        return nil
    }

    /// Returns the nearest `InheritedWidget` of type `T` above this element and registers this element as its
    /// dependent. When that widget changes, this element is marked for rebuild. Returns `nil` when none exists.
    public final func dependOnInheritedWidget<T: InheritedWidget>(of type: T.Type) -> T? {
        guard let ancestor = findAncestorElement(where: { ($0 as? InheritedElement)?.widget is T }),
            let inherited = ancestor as? InheritedElement,
            let widget = inherited.widget as? T
        else {
            return nil
        }
        inherited.addDependent(self)
        return widget
    }
}
