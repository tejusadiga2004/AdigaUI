import AdigaFoundation

/// The scroll offset of a scroll view, as a listenable value (Flutter's ScrollPosition, v1 subset).
///
/// Listeners run when `pixels` changes. The position does not clamp: `ScrollPhysics` does that (E14-S2-T2).
@MainActor
public final class ScrollPosition: ChangeNotifier {
    /// The scroll offset in logical points, from the start of the content.
    public private(set) var pixels: Double

    /// Creates a position at `pixels`.
    public init(pixels: Double = 0) {
        self.pixels = pixels
        super.init()
    }

    /// Sets the offset and notifies listeners when it changes.
    public func setPixels(_ value: Double) {
        guard value != pixels else { return }
        pixels = value
        notifyListeners()
    }
}

/// Owns a `ScrollPosition` and drives one `RenderViewport` (Flutter's ScrollController, v1 subset).
///
/// Attach it to a viewport with `attach(_:)`. From then on, `jumpTo(_:)` moves the viewport, and the viewport's
/// `maxScrollExtent` is available as `maxScrollExtent` after each layout. A controller can drive one viewport at a
/// time. Apps normally create one and hand it to a scroll widget, which attaches it.
@MainActor
public final class ScrollController {
    /// The position the controller reads and writes.
    public let position: ScrollPosition

    /// How offsets are limited to the scrollable range. Clamping only; see `ScrollPhysics`.
    public var physics = ScrollPhysics()

    private weak var viewport: RenderViewport?

    /// Creates a controller whose position starts at `initialScrollOffset`.
    public init(initialScrollOffset: Double = 0) {
        position = ScrollPosition(pixels: initialScrollOffset)
    }

    /// The current scroll offset.
    public var offset: Double {
        position.pixels
    }

    /// Whether a viewport is attached.
    public var hasClients: Bool {
        viewport != nil
    }

    /// How far the attached viewport can scroll, from its last layout. Zero when nothing is attached.
    public var maxScrollExtent: Double {
        viewport?.maxScrollExtent ?? 0
    }

    /// Attaches `viewport` and gives it the current offset. Replaces any earlier viewport. A correction the viewport
    /// makes during layout (to keep an anchored row in place) moves the position too.
    public func attach(_ viewport: RenderViewport) {
        self.viewport = viewport
        viewport.scrollOffset = position.pixels
        let position = self.position
        viewport.onScrollOffsetCorrected = { offset in
            position.setPixels(offset)
        }
    }

    /// Detaches the viewport. The position keeps its offset.
    public func detach() {
        viewport = nil
    }

    /// Extent of the attached viewport along its scroll axis, in logical points. Zero when nothing is attached.
    public var viewportExtent: Double {
        guard let viewport else { return 0 }
        return viewport.axis == .horizontal ? viewport.size.width : viewport.size.height
    }

    /// Total height of the content: the viewport height plus the scrollable range. Zero when nothing is attached.
    public var contentExtent: Double {
        viewport == nil ? 0 : viewportExtent + maxScrollExtent
    }

    /// Moves to `value`, in logical points. While a viewport is attached the value is clamped by `physics` to the
    /// scrollable range from its last layout, so call this after the first layout. Detached, the value is kept as is.
    public func jumpTo(_ value: Double) {
        let target = viewport.map { physics.clamp(value, maxScrollExtent: $0.maxScrollExtent) } ?? value
        position.setPixels(target)
        viewport?.scrollOffset = target
    }

    /// Moves by `delta` logical points from the current offset, clamped as `jumpTo` does.
    public func scrollBy(_ delta: Double) {
        jumpTo(offset + delta)
    }
}
