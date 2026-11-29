import Adiga

/// A Material 3 tooltip: a short message shown above `child` while the pointer is over it (E20-S2-T9).
///
/// Limits, for this version. The bubble is part of the layout, so it pushes `child` down while it shows, and it
/// appears at once, without the usual delay (the framework has no timers for this yet). A tooltip over a
/// window edge is not moved to fit.
public struct MaterialTooltip: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The text of the bubble.
    public var message: String
    /// The widget the tooltip describes.
    public var child: any Widget

    @State var hovered = false

    /// Creates a tooltip.
    public init(key: Key? = nil, message: String, child: any Widget) {
        self.key = key
        self.message = message
        self.child = child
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
        let pointer = Listener(
            onHoverEnter: { [self] in hovered = true },
            onHoverExit: { [self] in hovered = false },
            child: column
        )
        return Semantics(label: message, role: .text, child: pointer)
    }
}

/// A Material 3 dropdown: a box that shows the chosen option and opens a list of options under it (E20-S2-T5).
///
/// Limits, for this version. The list opens inline, so it pushes the content below it down, rather than floating over
/// it. The control is controlled: `selected` is the index of the chosen option, or nil for none, and the app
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
    /// Runs with the index of the option the user picks.
    public var onChanged: (@MainActor (Int) -> Void)?

    @State var open = false

    /// Creates a dropdown.
    public init(
        key: Key? = nil,
        options: [String],
        selected: Int?,
        placeholder: String = "Choose",
        onChanged: (@MainActor (Int) -> Void)? = nil
    ) {
        self.key = key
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
        var toggleAction: (@MainActor () -> Void)?
        toggleAction = { [self] in open = !open }
        let header = GestureDetector(onTap: toggleAction, child: DecoratedBox(
            color: colors.surface, cornerRadius: 4, borderWidth: 1, borderColor: colors.outline,
            child: Padding(padding: EdgeInsets(top: 12, left: 16, bottom: 12, right: 16), child:
                Row(children: [
                    Text(shown, style: valueStyle).lineLimit(1).expanded(),
                    Text(isOpen ? "▲" : "▼", style: typography.bodySmall),
                ]))
        ))

        var children: [any Widget] = [header]
        if isOpen {
            var rows: [any Widget] = []
            for (position, option) in options.enumerated() {
                var style = typography.bodyLarge
                style.color = position == selected ? colors.primary : colors.onSurface
                var pick: (@MainActor () -> Void)?
                if let handler = onChanged {
                    pick = { [self] in
                        handler(position)
                        open = false
                    }
                }
                rows.append(GestureDetector(onTap: pick, child:
                    Padding(padding: EdgeInsets(top: 12, left: 16, bottom: 12, right: 16), child: Text(option, style: style))))
            }
            children.append(DecoratedBox(color: colors.surface, cornerRadius: 4, borderWidth: 1,
                                         borderColor: colors.outlineVariant, child: Column(mainAxisSize: .min, children: rows)))
        }

        let label = selected == nil ? placeholder : shown
        return Semantics(label: "\(label), dropdown", role: .button, onTap: toggleAction,
                         child: SizedBox(width: 240, child: Column(mainAxisSize: .min, children: children)))
    }
}
