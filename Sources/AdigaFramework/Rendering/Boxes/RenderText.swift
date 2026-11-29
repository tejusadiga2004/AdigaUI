import AdigaFoundation
import AdigaGraphics

/// Lays out and paints one run of text in one style (Flutter's RenderParagraph, single span).
///
/// With a finite maximum width the text wraps there, and the box takes the wrapped size. Without one the text stays
/// on one line per explicit line break, and the box takes the natural size. Layout uses the owner's `textLayout`, so
/// measured widths match the backend that draws the text. Not yet: editing, selection, alignment, and rich spans.
public final class RenderText: RenderBox {
    /// Width used when the text has no maximum width. Large enough that no line wraps.
    static let unboundedWidth = 1_000_000.0

    /// The characters to draw.
    public var text: String {
        didSet {
            if oldValue != text {
                markNeedsLayout()
            }
        }
    }

    /// How the text is drawn.
    public var style: TextStyle {
        didSet {
            if oldValue != style {
                markNeedsLayout()
            }
        }
    }

    /// The most lines to draw, or nil for no limit. Text past the last line becomes an ellipsis.
    public var maxLines: Int? {
        didSet {
            if oldValue != maxLines {
                markNeedsLayout()
            }
        }
    }

    /// How the lines are placed across the box.
    public var alignment: TextAlignment {
        didSet {
            if oldValue != alignment {
                markNeedsLayout()
            }
        }
    }

    /// The width the text wraps at in the last layout. Painting uses the same width, so lines match the layout.
    private(set) var wrapWidth: Double = 0

    /// Creates a text box.
    public init(text: String, style: TextStyle, maxLines: Int? = nil, alignment: TextAlignment = .start) {
        self.text = text
        self.style = style
        self.maxLines = maxLines
        self.alignment = alignment
        super.init()
    }

    public override func performLayout(constraints: BoxConstraints) -> Size {
        let engine = owner?.textLayout ?? ApproximateTextLayout()
        if constraints.maxWidth.isFinite {
            wrapWidth = Swift.max(constraints.maxWidth, 1)
            let result = engine.layout(text, style: style, maxWidth: wrapWidth, maxLines: maxLines)
            return constraints.constrain(Size(width: result.width, height: result.height))
        }
        let natural = engine.layout(text, style: style, maxWidth: Self.unboundedWidth, maxLines: maxLines)
        // One pixel of slack keeps the backend from wrapping the last word on a float rounding difference.
        wrapWidth = natural.width.rounded(.up) + 1
        return constraints.constrain(Size(width: natural.width, height: natural.height))
    }

    public override func paint(into canvas: inout Canvas, offset: Offset) {
        guard !text.isEmpty, wrapWidth > 0 else { return }
        canvas.save()
        canvas.translate(offset)
        canvas.drawText(TextRun(text: text, style: style, width: wrapWidth, height: size.height,
                                maxLines: maxLines, alignment: alignment))
        canvas.restore()
    }
}
