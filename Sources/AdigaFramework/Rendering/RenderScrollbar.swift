import AdigaFoundation
import AdigaGraphics

/// A vertical scrollbar that shows the position of a `ScrollController` (Flutter's RenderScrollbar, vertical subset).
///
/// It is `thickness` wide and takes the full height it is given. It paints a thumb sized and placed by
/// `ScrollbarGeometry`, and repaints when the controller's offset changes. It paints nothing when the content fits.
///
/// Threading: render objects run on the main actor, as `AppRuntime` drives them. The controller is main-actor state,
/// so the code that reads or subscribes to it runs inside `MainActor.assumeIsolated`. `@unchecked Sendable` lets the
/// repaint listener capture the bar; it is only ever called on the main actor.
///
/// The bar takes pointer hits over its whole track, so a drag that starts on it reaches the `GestureDetector` around it
/// (see `ScrollView`). It fades out after the content stops moving (`ScrollbarFade`), using the owner's timers. Without
/// timers it stays visible. Not yet: horizontal bars.
public final class RenderScrollbar: RenderBox, @unchecked Sendable {
    /// Width of the bar, in logical points.
    public let thickness: Double

    /// Shortest thumb, in logical points.
    public let minThumbLength: Double

    /// Colour of the thumb.
    public var thumbColor: Color {
        didSet {
            if oldValue != thumbColor {
                markNeedsPaint()
            }
        }
    }

    /// The controller whose position the bar shows. Changing it moves the repaint subscription.
    public var controller: ScrollController? {
        didSet {
            guard oldValue !== controller else { return }
            MainActor.assumeIsolated {
                unsubscribe(from: oldValue)
                subscribe(to: controller)
            }
            markNeedsPaint()
        }
    }

    private var listenerID: ChangeNotifier.ListenerID?

    /// The axis the bar runs along.
    public var axis: Axis {
        didSet {
            if oldValue != axis {
                markNeedsLayout()
                markNeedsPaint()
            }
        }
    }

    /// How visible the bar is, from 0 to 1. It is 1 while the content moves and fades after it stops.
    public private(set) var fadeOpacity: Double = 1
    private var lastActivity: Duration?
    private var fadeGeneration = 0

    /// Creates a scrollbar for `controller`, `thickness` points wide.
    public init(
        controller: ScrollController? = nil,
        thickness: Double = 8,
        minThumbLength: Double = ScrollbarGeometry.minimumThumbLength,
        thumbColor: Color = Color(value: 0x8000_0000),
        axis: Axis = .vertical
    ) {
        self.thickness = thickness
        self.minThumbLength = minThumbLength
        self.thumbColor = thumbColor
        self.axis = axis
        self.controller = controller
        super.init()
        MainActor.assumeIsolated {
            subscribe(to: controller)
        }
    }

    /// The whole bar is a hit target, so a drag anywhere on it, not only on the thumb, can move the content.
    public override func hitTestSelf(_ position: Offset) -> Bool {
        true
    }

    /// Sizes the bar to `thickness` wide and the full available height. Repaints, since the content extent may have
    /// changed with the last layout of the viewport.
    public override func performLayout(constraints: BoxConstraints) -> Size {
        markNeedsPaint()
        if axis == .horizontal {
            let width = constraints.maxWidth.isFinite ? constraints.maxWidth : constraints.minWidth
            return Size(width: width, height: thickness)
        }
        let height = constraints.maxHeight.isFinite ? constraints.maxHeight : constraints.minHeight
        return Size(width: thickness, height: height)
    }

    /// Paints the thumb at the position the controller implies. Paints nothing without a controller or when the
    /// content fits.
    public override func paint(into canvas: inout Canvas, offset: Offset) {
        let track = size.height
        guard fadeOpacity > 0 else { return }
        let paint = Paint(color: thumbColor.withOpacity(thumbColor.opacity * fadeOpacity))
        if axis == .horizontal {
            guard let thumb = MainActor.assumeIsolated({ thumbOnTrack(trackLength: size.width) }) else { return }
            let left = offset.dx + thumb.start
            canvas.drawRect(
                Rect(left: left, top: offset.dy, right: left + thumb.length, bottom: offset.dy + thickness), paint)
            return
        }
        guard let thumb = MainActor.assumeIsolated({ thumbOnTrack(trackLength: track) }) else { return }
        let top = offset.dy + thumb.start
        canvas.drawRect(
            Rect(left: offset.dx, top: top, right: offset.dx + thickness, bottom: top + thumb.length), paint)
    }

    @MainActor
    private func thumbOnTrack(trackLength: Double) -> ScrollbarThumb? {
        guard let controller else { return nil }
        return ScrollbarGeometry.thumb(
            trackLength: trackLength,
            viewportExtent: controller.viewportExtent,
            contentExtent: controller.contentExtent,
            offset: controller.offset,
            maxScrollExtent: controller.maxScrollExtent,
            minThumbLength: minThumbLength)
    }

    /// Shows the bar in full, and starts the fade once the content has been still for `ScrollbarFade.hold` seconds.
    @MainActor
    private func reveal() {
        fadeOpacity = 1
        markNeedsPaint()
        guard let timers = owner?.timers else { return }
        lastActivity = timers.now()
        fadeGeneration += 1
        let generation = fadeGeneration
        timers.after(.milliseconds(Int(ScrollbarFade.hold * 1000))) { [weak self] in
            MainActor.assumeIsolated { self?.checkFade(generation) }
        }
    }

    /// Lowers the opacity for the time since the last activity, and keeps checking until the bar is gone.
    @MainActor
    private func checkFade(_ generation: Int) {
        guard generation == fadeGeneration, let timers = owner?.timers, let lastActivity else { return }
        let idle = seconds(timers.now() - lastActivity)
        let opacity = ScrollbarFade.opacity(idleSeconds: idle)
        if opacity != fadeOpacity {
            fadeOpacity = opacity
            markNeedsPaint()
        }
        guard opacity > 0 else { return }
        timers.after(.milliseconds(50)) { [weak self] in
            MainActor.assumeIsolated { self?.checkFade(generation) }
        }
    }

    @MainActor
    private func subscribe(to controller: ScrollController?) {
        guard let controller else { return }
        listenerID = controller.position.addListener { [weak self] in
            self?.reveal()
        }
    }

    @MainActor
    private func unsubscribe(from controller: ScrollController?) {
        guard let controller, let id = listenerID else { return }
        controller.position.removeListener(id)
        listenerID = nil
    }
}
