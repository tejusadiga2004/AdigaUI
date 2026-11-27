import AdigaGraphics

/// Sets the text style for a subtree (Flutter's DefaultTextStyle). `Text` widgets without their own style use it.
public struct DefaultTextStyle: InheritedWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The style that `Text` widgets below use when they have none of their own.
    public var style: TextStyle
    /// The subtree.
    public var child: (any Widget)?

    /// Creates a default text style for `child`.
    public init(key: Key? = nil, style: TextStyle, child: (any Widget)? = nil) {
        self.key = key
        self.style = style
        self.child = child
    }

    /// Rebuilds dependents when the style changes.
    public func updateShouldNotify(_ oldWidget: any InheritedWidget) -> Bool {
        (oldWidget as? DefaultTextStyle)?.style != style
    }
}

@MainActor
extension BuildContext {
    /// The nearest `DefaultTextStyle` above this context, registering it as a dependency.
    public var defaultTextStyle: TextStyle? {
        dependOnInheritedWidget(of: DefaultTextStyle.self)?.style
    }
}

/// A run of text laid out in one style (Flutter's Text, single span). See `RenderText`.
///
/// With no `style`, the text uses the nearest `DefaultTextStyle` above it, or the platform default. The text wraps
/// at the width its parent gives it, so wrap it in a `SizedBox` or a `Column` to set that width.
public struct Text: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The characters to draw. Line breaks start new lines.
    public var text: String
    /// The style, or nil to use the `DefaultTextStyle` above.
    public var style: TextStyle?

    /// Creates a text widget.
    public init(_ text: String, key: Key? = nil, style: TextStyle? = nil) {
        self.key = key
        self.text = text
        self.style = style
    }

    /// Resolves the style and hands the text to a leaf that owns the `RenderText`.
    public func build(context: any BuildContext) -> any Widget {
        TextLeaf(text: text, style: style ?? context.defaultTextStyle ?? TextStyle())
    }
}

/// The leaf that owns a `RenderText`, with its style already resolved. `Text` builds it.
struct TextLeaf: LeafRenderObjectWidget {
    var key: Key?
    var text: String
    var style: TextStyle

    func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderText(text: text, style: style)
    }

    func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let box = renderObject as? RenderText else { return }
        box.text = text
        box.style = style
    }
}
