import Adiga

/// A Material 3 tab bar with the body of the selected tab (E20-S2-T8).
///
/// Each tab is a label with a 3-point indicator under it, in the primary colour, when it is selected. The app keeps
/// the selected index and changes it in `onSelected`; the body for that index is shown below the bar at its own size. The tabs are controlled: `selected` is clamped to the range of the labels.
public struct MaterialTabs: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The label of each tab, in order.
    public var labels: [String]
    /// The index of the selected tab.
    public var selected: Int
    /// The body of each tab, in the same order as `labels`.
    public var bodies: [any Widget]
    /// Runs with the index of a tab when it is tapped.
    public var onSelected: (@MainActor (Int) -> Void)?

    /// Creates a tab bar.
    public init(
        key: Key? = nil,
        labels: [String],
        selected: Int,
        bodies: [any Widget],
        onSelected: (@MainActor (Int) -> Void)? = nil
    ) {
        self.key = key
        self.labels = labels
        self.selected = selected
        self.bodies = bodies
        self.onSelected = onSelected
    }

    public func build(context: any BuildContext) -> any Widget {
        let colors = context.materialColors
        let typography = context.materialTypography
        guard !labels.isEmpty else {
            return SizedBox(width: 0, height: 0)
        }
        let index = Swift.min(Swift.max(selected, 0), labels.count - 1)

        var tabs: [any Widget] = []
        for (position, label) in labels.enumerated() {
            let on = position == index
            var style = typography.titleSmall
            style.color = on ? colors.primary : colors.onSurfaceVariant
            // Content height: a tab must not fill the window, or the divider and body below are pushed out of view.
            let tab = Column(mainAxisSize: .min, children: [
                Padding(padding: EdgeInsets(top: 14, left: 16, bottom: 12, right: 16), child: Text(label, style: style)),
                SizedBox(height: 3, child: ColoredBox(color: on ? colors.primary : .transparent)),
            ])

            var tapAction: (@MainActor () -> Void)?
            if let handler = onSelected {
                tapAction = { handler(position) }
            }
            let tappable = GestureDetector(onTap: tapAction, child: tab)
            // expanded() must sit directly on the Row's child, so it wraps the Semantics, not the inner column.
            tabs.append(Semantics(label: on ? "\(label), selected" : label, role: .button, onTap: tapAction, child: tappable).expanded())
        }

        var children: [any Widget] = [Row(children: tabs), MaterialDivider()]
        if index < bodies.count {
            // Not expanded: the body sits under the tab bar. A flexible body was laid out with no visible height.
            children.append(bodies[index])
        }
        return Column(children: children)
    }
}
