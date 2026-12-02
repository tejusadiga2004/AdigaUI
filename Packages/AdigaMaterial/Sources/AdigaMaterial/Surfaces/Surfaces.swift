import Adiga

/// A Material 3 divider: a 1-point line in the outline-variant colour (E20-S2-T6).
public struct MaterialDivider: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?

    /// Creates a divider.
    public init(key: Key? = nil) {
        self.key = key
    }

    public func build(context: any BuildContext) -> any Widget {
        SizedBox(height: 1, child: ColoredBox(color: context.materialColors.outlineVariant))
    }
}

/// A Material 3 card: a surface with a rounded outline and 16 points of padding around its content (E20-S2-T6).
///
/// The card is flat: Material 3 "elevated" shadows are not drawn, so it has no elevation parameter.
public struct MaterialCard: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The content of the card.
    public var child: any Widget

    /// Creates a card around `child`.
    public init(key: Key? = nil, child: any Widget) {
        self.key = key
        self.child = child
    }

    /// Creates a card whose content comes from a block. Several widgets are stacked in a column.
    public init(key: Key? = nil, @WidgetBuilder child content: () -> [any Widget]) {
        self.init(key: key, child: singleChild(content()) ?? SizedBox())
    }

    public func build(context: any BuildContext) -> any Widget {
        let colors = context.materialColors
        return DecoratedBox(color: colors.surface, cornerRadius: 12, borderWidth: 1, borderColor: colors.outlineVariant,
                            child: Padding(padding: EdgeInsets.all(16), child: child))
    }
}

/// A Material 3 list tile: a title, an optional subtitle, and an optional tap action (E20-S2-T6).
///
/// The tile has the `.button` role when it can be tapped and `.text` otherwise. The title and subtitle show one line
/// each; longer text ends in an ellipsis.
public struct MaterialListTile: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The main line of text.
    public var title: String
    /// The second line, in a smaller style, or nil for one line.
    public var subtitle: String?
    /// Runs when the tile is tapped. Nil makes the tile static.
    public var onTap: (@MainActor () -> Void)?

    /// Creates a list tile.
    public init(
        _ title: String,
        subtitle: String? = nil,
        key: Key? = nil,
        onTap: (@MainActor () -> Void)? = nil
    ) {
        self.key = key
        self.title = title
        self.subtitle = subtitle
        self.onTap = onTap
    }

    public func build(context: any BuildContext) -> any Widget {
        let colors = context.materialColors
        let typography = context.materialTypography
        var titleStyle = typography.bodyLarge
        titleStyle.color = colors.onSurface
        var subtitleStyle = typography.bodyMedium
        subtitleStyle.color = colors.onSurfaceVariant

        var lines: [any Widget] = [Text(title, style: titleStyle).lineLimit(1)]
        if let subtitle {
            lines.append(Text(subtitle, style: subtitleStyle).lineLimit(1))
        }
        let body = Padding(padding: EdgeInsets(top: 12, left: 16, bottom: 12, right: 16), child: Column(mainAxisSize: .min, children: lines))
        let tappable = onTap != nil
        let row = GestureDetector(onTap: onTap, child: body)
        return Semantics(label: subtitle.map { "\(title), \($0)" } ?? title,
                         role: tappable ? .button : .text, onTap: onTap, child: row)
    }
}
