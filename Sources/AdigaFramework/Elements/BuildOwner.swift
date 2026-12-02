import AdigaPlatform

/// Tracks dirty elements and rebuilds them in the build phase of each frame (Design §4.5, E5-S1).
///
/// Elements call `markNeedsBuild()`, which adds them here and requests a frame from the
/// `FrameScheduler`. The owner registers one persistent frame callback that runs `buildScope()`.
///
/// `buildScope()` always takes the shallowest dirty element first, so a parent rebuilds before its
/// children. A parent that rebuilds a child updates it in place, which clears the child's dirty flag,
/// so the child is not rebuilt a second time in the same frame.
///
/// Global keys: `element(for:)` finds the mounted or deactivated element that holds a global key. Deactivated
/// elements wait in the inactive list until the end of the build scope. `finalizeTree()` unmounts the ones
/// that were not reinserted.
///
/// Not yet: build-scope profiling.
@MainActor
public final class BuildOwner {
    private struct WeakElement {
        weak var element: Element?
    }

    private let scheduler: FrameScheduler
    /// Saved `@State` values to give back as components mount, or nil to start fresh. Set before the first frame.
    public var restoration: StateRestoration?
    /// Dirty elements grouped by depth. The shallowest group is found without scanning every element.
    private var dirtyByDepth: [Int: DirtyQueue] = [:]
    private var rebuilding: Element?
    /// Elements with a global key that are mounted and active, by key.
    private var globalElements: [Key: WeakElement] = [:]
    /// Deactivated elements with a global key, waiting for reinsertion in this build scope.
    private var inactive: [Key: Element] = [:]
    /// Keys whose deactivated elements survive the end of the build scope (keep-alive), oldest first.
    private var kept: [Key] = []

    /// The active element that holds the global key `key`, or `nil`.
    public func element(for key: Key) -> Element? {
        globalElements[key]?.element
    }

    /// Creates an owner that builds during the persistent phase of `scheduler`'s frames.
    public init(scheduler: FrameScheduler) {
        self.scheduler = scheduler
        scheduler.addPersistentFrameCallback { [weak self] _ in
            self?.buildScope()
        }
    }

    /// `true` when at least one mounted element is waiting to rebuild.
    public var hasDirtyElements: Bool {
        dirtyByDepth.values.contains { queue in
            queue.elements.contains { element in element.dirty && element.mounted }
        }
    }

    /// Adds `element` to the dirty list and requests a frame. Called by `Element.markNeedsBuild()`,
    /// which has already set the element's dirty flag.
    func scheduleBuild(for element: Element) {
        assert(element !== rebuilding, "markNeedsBuild() called on an element while it is rebuilding")
        dirtyByDepth[element.depth, default: DirtyQueue()].append(element)
        scheduler.scheduleFrame()
    }

    /// Rebuilds every dirty element, shallowest first. Elements marked dirty during this scope are
    /// rebuilt in the same scope. Elements unmounted while waiting are skipped.
    ///
    /// Not reentrant: calling this from a build is a programming error.
    public func buildScope() {
        precondition(rebuilding == nil, "buildScope() called during a build")
        while let next = takeNextDirtyElement() {
            rebuilding = next
            next.rebuild()
            rebuilding = nil
        }
        finalizeTree()
    }

    /// Unmounts every deactivated element that was not reinserted during the build scope, except kept ones.
    func finalizeTree() {
        let keptKeys = Set(kept)
        for key in inactive.keys where !keptKeys.contains(key) {
            inactive.removeValue(forKey: key)?.unmount()
        }
    }

    /// Keeps the deactivated element for `key` past the end of the build scope, so a parent can reinsert it later.
    /// When more than `capacity` keys are kept, the oldest is released and its element unmounted.
    func keep(_ key: Key, capacity: Int) {
        kept.removeAll { $0 == key }
        kept.append(key)
        while kept.count > capacity {
            releaseKept(kept.removeFirst())
        }
    }

    /// Stops keeping `key`. Call it before the element is reinserted, so the element is not unmounted.
    func unkeep(_ key: Key) {
        kept.removeAll { $0 == key }
    }

    /// Stops keeping `key` and unmounts its deactivated element, if one is waiting.
    func releaseKept(_ key: Key) {
        unkeep(key)
        inactive.removeValue(forKey: key)?.unmount()
    }

    /// Records an active element with a global key.
    func register(_ element: Element, key: Key) {
        globalElements[key] = WeakElement(element: element)
    }

    /// Forgets `element` if it is still the registered holder of `key`.
    func unregister(_ element: Element, key: Key) {
        if globalElements[key]?.element === element {
            globalElements[key] = nil
        }
    }

    /// Moves `element` to the inactive list. An older inactive element with the same key is unmounted.
    func deactivate(_ element: Element, key: Key) {
        if let previous = inactive[key], previous !== element {
            previous.unmount()
        }
        inactive[key] = element
        element.deactivate()
    }

    /// Removes and returns the inactive element for `key` when `widget` can update it. Otherwise `nil`.
    func takeInactive(key: Key, matching widget: any Widget) -> Element? {
        guard let element = inactive[key], canUpdate(element.widget, widget) else { return nil }
        inactive[key] = nil
        return element
    }

    /// Removes and returns the shallowest live dirty element, or `nil` when none remain.
    /// Stale entries (clean or unmounted) are dropped on the way.
    private func takeNextDirtyElement() -> Element? {
        while let depth = dirtyByDepth.keys.min() {
            let next = dirtyByDepth[depth]?.popFirst()
            if dirtyByDepth[depth]?.isEmpty == true {
                dirtyByDepth[depth] = nil
            }
            if let next, next.dirty, next.mounted {
                return next
            }
        }
        return nil
    }
}

/// First-in, first-out queue of dirty elements at one depth. `popFirst` advances a head index and compacts the
/// storage once half of it has been consumed, so each pop is amortized constant time.
@MainActor
private struct DirtyQueue {
    private var items: [Element] = []
    private var head = 0

    var isEmpty: Bool { head >= items.count }

    var elements: ArraySlice<Element> { items[head...] }

    mutating func append(_ element: Element) {
        items.append(element)
    }

    mutating func popFirst() -> Element? {
        guard head < items.count else { return nil }
        let element = items[head]
        head += 1
        if head * 2 >= items.count {
            items.removeFirst(head)
            head = 0
        }
        return element
    }
}
