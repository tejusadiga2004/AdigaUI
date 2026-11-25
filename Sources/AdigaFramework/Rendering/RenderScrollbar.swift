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
/// Not yet: horizontal bars, dragging the thumb (needs the gesture arena, E13), and fade-out.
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

    /// Creates a scrollbar for `controller`, `thickness` points wide.
    public init(
        controller: ScrollController? = nil,
        thickness: Double = 8,
        minThumbLength: Double = 24,
        thumbColor: Color = Color(value: 0x8000_0000)
    ) {
        self.thickness = thickness
        self.minThumbLength = minThumbLength
        self.thumbColor = thumbColor
        self.controller = controller
        super.init()
        MainActor.assumeIsolated {
            subscribe(to: controller)
        }
    }

    /// Sizes the bar to `thickness` wide and the full available height. Repaints, since the content extent may have
    /// changed with the last layout of the viewport.
    public override func performLayout(constraints: BoxConstraints) -> Size {
        markNeedsPaint()
        let height = constraints.maxHeight.isFinite ? constraints.maxHeight : constraints.minHeight
        return Size(width: thickness, height: height)
    }

    /// Paints the thumb at the position the controller implies. Paints nothing without a controller or when the
    /// content fits.
    public override func paint(into canvas: inout Canvas, offset: Offset) {
        let track = size.height
        guard let thumb = MainActor.assumeIsolated({ thumbOnTrack(trackLength: track) }) else { return }
        let top = offset.dy + thumb.start
        canvas.drawRect(
            Rect(left: offset.dx, top: top, right: offset.dx + thickness, bottom: top + thumb.length),
            Paint(color: thumbColor))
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

    @MainActor
    private func subscribe(to controller: ScrollController?) {
        guard let controller else { return }
        listenerID = controller.position.addListener { [weak self] in
            self?.markNeedsPaint()
        }
    }

    @MainActor
    private func unsubscribe(from controller: ScrollController?) {
        guard let controller, let id = listenerID else { return }
        controller.position.removeListener(id)
        listenerID = nil
    }
}
