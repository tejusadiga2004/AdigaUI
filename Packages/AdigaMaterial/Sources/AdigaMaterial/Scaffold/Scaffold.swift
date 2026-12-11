import Adiga

/// A Material 3 top app bar: a title, with optional leading and trailing widgets (E20-S2-T7).
///
/// It is 64 points tall, with its content centred vertically. The background is the surface colour unless
/// `backgroundColor` is set, and the title uses `foregroundColor` (default on-surface). Calling `.background(_:)`
/// directly on an `AppBar` sets `backgroundColor`, so it colours the bar itself.
/// The title shows one line and ends in an ellipsis when it is too long.
public struct AppBar: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The title, in the title-large style.
    public var title: String
    /// A widget before the title, such as a back button, or nil.
    public var leading: (any Widget)?
    /// Widgets after the title, such as icon buttons.
    public var actions: [any Widget]
    /// The bar's background, or nil for the theme's surface colour.
    public var backgroundColor: Color?
    /// The title's colour, or nil for the theme's on-surface colour.
    public var foregroundColor: Color?

    /// Creates an app bar.
    public init(
        _ title: String,
        key: Key? = nil,
        leading: (any Widget)? = nil,
        actions: [any Widget] = [],
        backgroundColor: Color? = nil,
        foregroundColor: Color? = nil
    ) {
        self.key = key
        self.title = title
        self.leading = leading
        self.actions = actions
        self.backgroundColor = backgroundColor
        self.foregroundColor = foregroundColor
    }

    /// Returns this app bar with its own background set to `color`.
    ///
    /// This takes precedence over the generic `Widget.background(_:)` when the value is typed as `AppBar`, so the
    /// colour fills the bar rather than being hidden behind it. Chain it before other modifiers.
    public func background(_ color: Color) -> AppBar {
        var copy = self
        copy.backgroundColor = color
        return copy
    }

    /// Returns this app bar with the title colour set to `color`.
    public func foregroundColor(_ color: Color) -> AppBar {
        var copy = self
        copy.foregroundColor = color
        return copy
    }

    public func build(context: any BuildContext) -> any Widget {
        let colors = context.materialColors
        var style = context.materialTypography.titleLarge
        style.color = foregroundColor ?? colors.onSurface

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
        let row = Row(crossAxisAlignment: .center, children: children)
        return SizedBox(height: 64, child: ColoredBox(
            color: backgroundColor ?? colors.surface,
            child: Padding(padding: EdgeInsets(top: 0, left: 16, bottom: 0, right: 16), child: row)
        ))
    }
}

/// A Material 3 screen layout: an optional app bar above a body that fills the rest of the window (E20-S2-T7).
///
/// The background is the surface colour. The body is laid out in the space left under the app bar, so it needs the
/// window's height, which the app provides.
public struct Scaffold: ComponentWidget {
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
