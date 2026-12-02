import AdigaFoundation

/// Changes to some fields of a `TextStyle`. A field left nil keeps the value of the style it is applied to (Flutter's
/// `TextStyle` with null fields), so a span can change the colour and keep the size of its parent.
public struct TextStyleOverride: Hashable, Sendable {
    /// The font family, or nil to keep the inherited one.
    public var fontFamily: String?
    /// The font size in logical points, or nil to keep the inherited one.
    public var fontSize: Double?
    /// The font weight, or nil to keep the inherited one.
    public var weight: FontWeight?
    /// Whether the text is italic, or nil to keep the inherited one.
    public var italic: Bool?
    /// The colour, or nil to keep the inherited one.
    public var color: Color?

    /// Creates an override. Leave a field nil to keep the inherited value.
    public init(
        fontFamily: String? = nil,
        fontSize: Double? = nil,
        weight: FontWeight? = nil,
        italic: Bool? = nil,
        color: Color? = nil
    ) {
        self.fontFamily = fontFamily
        self.fontSize = fontSize
        self.weight = weight
        self.italic = italic
        self.color = color
    }

    /// `base` with this override's set fields replaced.
    public func applied(to base: TextStyle) -> TextStyle {
        TextStyle(
            fontFamily: fontFamily ?? base.fontFamily,
            fontSize: fontSize ?? base.fontSize,
            weight: weight ?? base.weight,
            italic: italic ?? base.italic,
            color: color ?? base.color)
    }
}

/// A piece of text with one resolved style: the output of flattening a `TextSpan` tree.
public struct StyledRun: Hashable, Sendable {
    /// The characters of this piece.
    public var text: String
    /// The style they are drawn in.
    public var style: TextStyle

    /// Creates a styled piece.
    public init(text: String, style: TextStyle) {
        self.text = text
        self.style = style
    }
}

/// Text made of spans that each change the style of their own text and their children's (Flutter's TextSpan). A span
/// draws its `text`, then its `children` in order, all in its resolved style. Unset style fields come from the enclosing
/// span, and the root span takes the base style it is flattened against.
public struct TextSpan: Hashable, Sendable {
    /// The text of this span, drawn before its children, or nil for none.
    public var text: String?
    /// How this span changes the style it inherits, or nil to inherit it unchanged.
    public var style: TextStyleOverride?
    /// The spans drawn after this span's text, in order.
    public var children: [TextSpan]

    /// Creates a span.
    public init(text: String? = nil, style: TextStyleOverride? = nil, children: [TextSpan] = []) {
        self.text = text
        self.style = style
        self.children = children
    }

    /// All the text of this span and its children, with no styling.
    public var plainText: String {
        (text ?? "") + children.map(\.plainText).joined()
    }

    /// The text as styled pieces, resolved against `base`. Empty pieces are dropped, and neighbouring pieces with the
    /// same style are joined, so a plain span gives one piece.
    public func flattened(base: TextStyle) -> [StyledRun] {
        var pieces: [StyledRun] = []
        append(to: &pieces, base: base)
        return pieces
    }

    private func append(to pieces: inout [StyledRun], base: TextStyle) {
        let resolved = style?.applied(to: base) ?? base
        if let text, !text.isEmpty {
            if let last = pieces.last, last.style == resolved {
                pieces[pieces.count - 1].text += text
            } else {
                pieces.append(StyledRun(text: text, style: resolved))
            }
        }
        for child in children {
            child.append(to: &pieces, base: resolved)
        }
    }
}
