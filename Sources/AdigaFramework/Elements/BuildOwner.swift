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
    private var dirtyElements: [Element] = []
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
        dirtyElements.contains { $0.dirty && $0.mounted }
    }

    /// Adds `element` to the dirty list and requests a frame. Called by `Element.markNeedsBuild()`,
    /// which has already set the element's dirty flag.
    func scheduleBuild(for element: Element) {
        assert(element !== rebuilding, "markNeedsBuild() called on an element while it is rebuilding")
        dirtyElements.append(element)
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
        dirtyElements.removeAll { !($0.dirty && $0.mounted) }
        guard var best = dirtyElements.indices.first else { return nil }
        for index in dirtyElements.indices where dirtyElements[index].depth < dirtyElements[best].depth {
            best = index
        }
        return dirtyElements.remove(at: best)
    }
}
