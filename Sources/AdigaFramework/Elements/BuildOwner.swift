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
/// Not yet: `finalizeTree` and the inactive list (elements unmount immediately, Element.swift),
/// build-scope profiling, and GlobalKey reparenting.
@MainActor
public final class BuildOwner {
    private let scheduler: FrameScheduler
    /// Dirty elements grouped by depth. The shallowest group is found without scanning every element.
    private var dirtyByDepth: [Int: DirtyQueue] = [:]
    private var rebuilding: Element?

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
