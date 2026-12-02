import Adiga

/// A Material 3 top app bar: a title, with optional leading and trailing widgets (E20-S2-T7).
///
/// It is 64 points tall on the surface colour. The title shows one line and ends in an ellipsis when it is too long.
public struct MaterialAppBar: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The title, in the title-large style.
    public var title: String
    /// A widget before the title, such as a back button, or nil.
    public var leading: (any Widget)?
    /// Widgets after the title, such as icon buttons.
    public var actions: [any Widget]

    /// Creates an app bar.
    public init(
        _ title: String,
        key: Key? = nil,
        leading: (any Widget)? = nil,
        actions: [any Widget] = []
    ) {
        self.key = key
        self.title = title
        self.leading = leading
        self.actions = actions
    }

    public func build(context: any BuildContext) -> any Widget {
        let colors = context.materialColors
        var style = context.materialTypography.titleLarge
        style.color = colors.onSurface

        var children: [any Widget] = []
        if let leading {
            children.append(leading)
            children.append(SizedBox(width: 8))
        }
        children.append(Text(title, style: style).lineLimit(1).expanded())
        for action in actions {
            children.append(SizedBox(width: 8))
            children.append(action)
        }
        let row = Row(children: children)
        return SizedBox(height: 64, child: ColoredBox(
            color: colors.surface,
            child: Padding(padding: EdgeInsets(top: 0, left: 16, bottom: 0, right: 16), child: row)
        ))
    }
}

/// A Material 3 screen layout: an optional app bar above a body that fills the rest of the window (E20-S2-T7).
///
/// The background is the surface colour. The body is laid out in the space left under the app bar, so it needs the
/// window's height, which the app provides.
public struct MaterialScaffold: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The app bar at the top, or nil for none.
    public var appBar: (any Widget)?
    /// The content under the app bar.
    public var body: any Widget

    /// Creates a scaffold.
    public init(key: Key? = nil, appBar: (any Widget)? = nil, body: any Widget) {
        self.key = key
        self.appBar = appBar
        self.body = body
    }

    /// Creates a scaffold whose body comes from a block. Several widgets are stacked in a column.
    public init(key: Key? = nil, appBar: (any Widget)? = nil, @WidgetBuilder body content: () -> [any Widget]) {
        self.init(key: key, appBar: appBar, body: singleChild(content()) ?? SizedBox())
    }

    public func build(context: any BuildContext) -> any Widget {
        var children: [any Widget] = []
        if let appBar {
            children.append(appBar)
        }
        children.append(body.expanded())
        return ColoredBox(color: context.materialColors.surface, child: Column(children: children))
    }
}
