import Adiga

/// A Material 3 slider: a track with a thumb that is dragged left and right (E20-S2-T4).
///
/// The slider is controlled: it shows `value`, and reports each new value through `onChanged` while the thumb is
/// dragged. The value runs from 0 to 1. The slider is `width` points wide and 40 points tall. Dragging uses the
/// horizontal drag gesture, and a tap on the track sets the value to where it landed.
///
/// Screen readers get the slider role with the value as a percentage.
public struct MaterialSlider: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The value, from 0 to 1.
    public var value: Double
    /// The width of the track in logical points.
    public var width: Double
    /// The name read by screen readers, such as "Volume".
    public var label: String
    /// Runs with each new value while the thumb moves.
    public var onChanged: (@MainActor (Double) -> Void)?

    /// The value during a drag, from the last movement, or nil when no drag is running.
    @State var dragValue: Double?

    /// Creates a slider.
    public init(
        key: Key? = nil,
        value: Double,
        width: Double = 240,
        label: String = "Slider",
        onChanged: (@MainActor (Double) -> Void)? = nil
    ) {
        self.key = key
        self.value = Swift.min(Swift.max(value, 0), 1)
        self.width = width
        self.label = label
        self.onChanged = onChanged
    }

    public func build(context: any BuildContext) -> any Widget {
        let colors = context.materialColors
        let shown = Swift.min(Swift.max(dragValue ?? value, 0), 1)
        let filled = shown * width
        let thumbLeft = Swift.min(Swift.max(filled - 10, 0), width - 20)

        let track = SizedBox(width: width, height: 40, child: Stack(children: [
            DecoratedBox(color: colors.surfaceVariant, cornerRadius: 2)
                .positioned(left: 0, top: 18, width: width, height: 4),
            DecoratedBox(color: colors.primary, cornerRadius: 2)
                .positioned(left: 0, top: 18, width: filled, height: 4),
            DecoratedBox(color: colors.primary, cornerRadius: 10)
                .positioned(left: thumbLeft, top: 10, width: 20, height: 20),
        ]))

        let handler = onChanged
        var move: (@MainActor (Double) -> Void)?
        var finish: (@MainActor () -> Void)?
        if let handler, width > 0 {
            move = { [self] delta in
                // Each delta builds on the value the last one reached, so the drag tracks the pointer.
                let next = Swift.min(Swift.max((dragValue ?? value) + delta / width, 0), 1)
                dragValue = next
                handler(next)
            }
            finish = { [self] in dragValue = nil }
        }
        var tapTo: (@MainActor (Offset) -> Void)?
        if let handler, width > 0 {
            tapTo = { position in handler(Swift.min(Swift.max(position.dx / width, 0), 1)) }
        }
        let draggable = Listener(
            onTapAt: tapTo,
            onHorizontalDragUpdate: move,
            onHorizontalDragEnd: finish,
            child: track
        )
        let percent = Int((shown * 100).rounded())
        return Semantics(label: label, role: .slider, value: "\(percent) percent", child: draggable)
    }
}
