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
    /// The most lines to show, or nil for no limit. Text past the last line is replaced by an ellipsis.
    public var maxLines: Int?
    /// How the lines are placed across the width.
    public var alignment: TextAlignment

    /// The spans of a rich text (`Text.rich`), or nil for plain text. When set, `text` is its plain text.
    public var span: TextSpan?

    /// Creates a text widget.
    public init(
        _ text: String, key: Key? = nil, style: TextStyle? = nil,
        maxLines: Int? = nil, alignment: TextAlignment = .start
    ) {
        self.key = key
        self.text = text
        self.style = style
        self.maxLines = maxLines
        self.alignment = alignment
        self.span = nil
    }

    /// A text widget that draws `span` and its children, each in its own style (Flutter's Text.rich). Unset style
    /// fields come from `style`, or from the `DefaultTextStyle` above when it is nil.
    public static func rich(
        _ span: TextSpan, key: Key? = nil, style: TextStyle? = nil,
        maxLines: Int? = nil, alignment: TextAlignment = .start
    ) -> Text {
        var widget = Text(span.plainText, key: key, style: style, maxLines: maxLines, alignment: alignment)
        widget.span = span
        return widget
    }

    /// The same text showing at most `lines` lines (nil for no limit), with an ellipsis after the last one.
    public func lineLimit(_ lines: Int?) -> Text {
        var copy = self
        copy.maxLines = lines
        return copy
    }

    /// The same text with its lines placed at `alignment`.
    public func multilineTextAlignment(_ alignment: TextAlignment) -> Text {
        var copy = self
        copy.alignment = alignment
        return copy
    }

    /// Resolves the style and hands the text to a leaf that owns the `RenderText`.
    public func build(context: any BuildContext) -> any Widget {
        let resolved = style ?? context.defaultTextStyle ?? TextStyle()
        let runs = span?.flattened(base: resolved) ?? []
        return TextLeaf(text: text, style: resolved, maxLines: maxLines, alignment: alignment, runs: runs)
    }
}

/// The leaf that owns a `RenderText`, with its style already resolved. `Text` builds it.
struct TextLeaf: LeafRenderObjectWidget {
    var key: Key?
    var text: String
    var style: TextStyle
    var maxLines: Int?
    var alignment: TextAlignment
    var runs: [StyledRun] = []

    func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderText(text: text, style: style, maxLines: maxLines, alignment: alignment, runs: runs)
    }

    func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let box = renderObject as? RenderText else { return }
        box.text = text
        box.style = style
        box.maxLines = maxLines
        box.alignment = alignment
        box.runs = runs
    }
}
