import Adiga

/// A weak reference to an element, so a closure held by a render object does not keep the element alive.
@MainActor
final class ElementRef {
    weak var element: Element?

    init(_ element: Element?) {
        self.element = element
    }
}

/// The delay timer and overlay entry that a tooltip keeps between builds.
@MainActor
final class TooltipDriver {
    var controller: AnimationController?
    var entry: OverlayEntry?

    /// Calls `show` once `delay` has passed, unless `cancel()` runs first. A zero delay, or no scheduler, shows at once.
    func begin(scheduler: (any TickerScheduler)?, delay: Duration, show: @escaping @MainActor () -> Void) {
        cancelTimer()
        let timer = AnimationController(scheduler: scheduler, duration: delay)
        timer.onStatusChanged = { status in
            if status == .completed { show() }
        }
        controller = timer
        timer.forward()
    }

    func cancelTimer() {
        controller?.dispose()
        controller = nil
    }

    func cancel() {
        cancelTimer()
        entry?.remove()
        entry = nil
    }
}

/// A Material 3 tooltip: a short message shown below `child` while the pointer is over it (E20-S2-T9).
///
/// The bubble appears after `waitDuration` (500 ms by default) and goes when the pointer leaves. Give it an
/// `overlay` (an `OverlayController` whose `Overlay` sits above the tooltip) and the bubble floats over the content,
/// under the child, without moving anything and without taking pointer events. With no `overlay` the bubble is part of
/// the layout and pushes `child` down while it shows. A tooltip near a window edge is not moved to fit.
public struct MaterialTooltip: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The text of the bubble.
    public var message: String
    /// How long the pointer must stay over the child before the bubble shows.
    public var waitDuration: Duration
    /// Where a floating bubble is shown, or nil to show it in the layout.
    public var overlay: OverlayController?
    /// The widget the tooltip describes.
    public var child: any Widget

    @State var hovered = false
    @State var driver = TooltipDriver()

    /// Creates a tooltip.
    public init(
        key: Key? = nil, message: String, waitDuration: Duration = .milliseconds(500),
        overlay: OverlayController? = nil, child: any Widget
    ) {
        self.key = key
        self.message = message
        self.waitDuration = waitDuration
        self.overlay = overlay
        self.child = child
    }

    public func dispose(context: any BuildContext) {
        driver.cancel()
    }

    public func build(context: any BuildContext) -> any Widget {
        let colors = context.materialColors
        var style = context.materialTypography.bodySmall
        style.color = colors.surface
        let bubble = DecoratedBox(color: colors.onSurface, cornerRadius: 4, child:
            Padding(padding: EdgeInsets(top: 4, left: 8, bottom: 4, right: 8), child: Text(message, style: style)))

        var children: [any Widget] = []
        if hovered {
            children.append(Padding(padding: EdgeInsets(top: 0, left: 0, bottom: 4, right: 0), child: bubble))
        }
        children.append(child)
        let column = Column(mainAxisSize: .min, children: children)

        let scheduler = context.tickerScheduler
        let ref = ElementRef(context as? Element)
        let driver = driver
        let overlay = overlay
        let delay = waitDuration
        let pointer = Listener(
            onHoverEnter: { [self] in
                driver.begin(scheduler: scheduler, delay: delay) { [self] in
                    if let overlay, let frame = ref.element?.globalFrame {
                        driver.entry?.remove()
                        driver.entry = overlay.insert { _ in
                            IgnorePointer(ignoring: true, child: Stack(children: [
                                bubble.positioned(left: frame.left, top: frame.bottom + 4)
                            ]))
                        }
                    } else {
                        hovered = true
                    }
                }
            },
            onHoverExit: { [self] in
                driver.cancel()
                hovered = false
            },
            child: column
        )
        return Semantics(label: message, role: .text, child: pointer)
    }
}

/// A Material 3 dropdown: a box that shows the chosen option and opens a list of options under it (E20-S2-T5).
///
/// Give it an `overlay` (an `OverlayController` whose `Overlay` sits above the dropdown) and the list floats over the
/// content under the box, and a tap anywhere else closes it. With no `overlay` the list opens inline and pushes the
/// content below it down. The control is controlled: `selected` is the index of the chosen option, or nil for none, and the app
/// changes it in `onChanged`. The menu closes after a choice.
public struct MaterialDropdown: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The options, in order.
    public var options: [String]
    /// The index of the chosen option, or nil.
    public var selected: Int?
    /// The text shown when nothing is chosen.
    public var placeholder: String
    /// Where the open list floats, or nil to open it in the layout.
    public var overlay: OverlayController?
    /// Runs with the index of the option the user picks.
    public var onChanged: (@MainActor (Int) -> Void)?

    @State var open = false
    @State var floating = FloatingList()

    /// Creates a dropdown.
    public init(
        key: Key? = nil,
        options: [String],
        selected: Int?,
        placeholder: String = "Choose",
        overlay: OverlayController? = nil,
        onChanged: (@MainActor (Int) -> Void)? = nil
    ) {
        self.key = key
        self.overlay = overlay
        self.options = options
        self.selected = selected
        self.placeholder = placeholder
        self.onChanged = onChanged
    }

    public func build(context: any BuildContext) -> any Widget {
        let colors = context.materialColors
        let typography = context.materialTypography
        var shown = placeholder
        if let chosen = selected, chosen >= 0, chosen < options.count {
            shown = options[chosen]
        }
        var valueStyle = typography.bodyLarge
        valueStyle.color = selected == nil ? colors.onSurfaceVariant : colors.onSurface

        let isOpen = open
        let overlay = overlay
        let ref = ElementRef(context as? Element)
        let floating = floating

        // Closing removes the floating list, if there is one, and clears the open flag.
        let close: @MainActor () -> Void = { [self] in
            open = false
            floating.entry?.remove()
            floating.entry = nil
        }

        var rows: [any Widget] = []
        for (position, option) in options.enumerated() {
            var style = typography.bodyLarge
            style.color = position == selected ? colors.primary : colors.onSurface
            var pick: (@MainActor () -> Void)?
            if let handler = onChanged {
                pick = {
                    handler(position)
                    close()
                }
            }
            rows.append(GestureDetector(onTap: pick, child:
                Padding(padding: EdgeInsets(top: 12, left: 16, bottom: 12, right: 16), child: Text(option, style: style))))
        }
        let list = DecoratedBox(color: colors.surface, cornerRadius: 4, borderWidth: 1,
                                borderColor: colors.outlineVariant, child: Column(mainAxisSize: .min, children: rows))

        let toggleAction: @MainActor () -> Void = { [self] in
            if open {
                close()
                return
            }
            open = true
            if let overlay, let frame = ref.element?.globalFrame {
                floating.entry = overlay.insert { _ in
                    Stack(children: [
                        // The scrim covers the window, so a tap outside the list closes it.
                        GestureDetector(onTap: close, child: ColoredBox(color: .transparent))
                            .positioned(left: 0, top: 0, right: 0, bottom: 0),
                        SizedBox(width: frame.width, child: list)
                            .positioned(left: frame.left, top: frame.bottom),
                    ])
                }
            }
        }
        let header = GestureDetector(onTap: toggleAction, child: DecoratedBox(
            color: colors.surface, cornerRadius: 4, borderWidth: 1, borderColor: colors.outline,
            child: Padding(padding: EdgeInsets(top: 12, left: 16, bottom: 12, right: 16), child:
                Row(children: [
                    Text(shown, style: valueStyle).lineLimit(1).expanded(),
                    Text(isOpen ? "▲" : "▼", style: typography.bodySmall),
                ]))
        ))

        var children: [any Widget] = [header]
        if isOpen && overlay == nil {
            children.append(list)
        }

        let label = selected == nil ? placeholder : shown
        return Semantics(label: "\(label), dropdown", role: .button, onTap: toggleAction,
                         child: SizedBox(width: 240, child: Column(mainAxisSize: .min, children: children)))
    }

    public func dispose(context: any BuildContext) {
        floating.entry?.remove()
        floating.entry = nil
    }
}

/// The overlay entry that an open dropdown keeps between builds.
@MainActor
final class FloatingList {
    var entry: OverlayEntry?
}
