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

    /// The styled pieces of a rich paragraph (`TextSpan`), or empty for plain text. When set, the pieces are laid out and
    /// drawn together, and `text` is their joined text.
    public var runs: [StyledRun] {
        didSet {
            if oldValue != runs {
                markNeedsLayout()
            }
        }
    }

    /// The width the text wraps at in the last layout. Painting uses the same width, so lines match the layout.
    private(set) var wrapWidth: Double = 0

    /// The characters laid out and drawn: the pieces' text when rich, else `text`.
    private var shownText: String {
        runs.isEmpty ? text : runs.map(\.text).joined()
    }

    /// Creates a text box.
    public init(
        text: String, style: TextStyle, maxLines: Int? = nil, alignment: TextAlignment = .start,
        runs: [StyledRun] = []
    ) {
        self.text = text
        self.style = style
        self.maxLines = maxLines
        self.alignment = alignment
        self.runs = runs
        super.init()
    }

    public override func performLayout(constraints: BoxConstraints) -> Size {
        let engine = owner?.textLayout ?? ApproximateTextLayout()
        if constraints.maxWidth.isFinite {
            wrapWidth = Swift.max(constraints.maxWidth, 1)
            let result = measure(engine, maxWidth: wrapWidth)
            return constraints.constrain(Size(width: result.width, height: result.height))
        }
        let natural = measure(engine, maxWidth: Self.unboundedWidth)
        // One pixel of slack keeps the backend from wrapping the last word on a float rounding difference.
        wrapWidth = natural.width.rounded(.up) + 1
        return constraints.constrain(Size(width: natural.width, height: natural.height))
    }

    /// Lays out the plain text, or the pieces of a rich paragraph, wrapped at `maxWidth`.
    private func measure(_ engine: any TextLayoutEngine, maxWidth: Double) -> TextLayoutResult {
        if runs.isEmpty {
            return engine.layout(text, style: style, maxWidth: maxWidth, maxLines: maxLines)
        }
        return engine.layoutRuns(runs, maxWidth: maxWidth, maxLines: maxLines)
    }

    public override func paint(into canvas: inout Canvas, offset: Offset) {
        guard !shownText.isEmpty, wrapWidth > 0 else { return }
        canvas.save()
        canvas.translate(offset)
        canvas.drawText(TextRun(text: shownText, style: style, width: wrapWidth, height: size.height,
                                maxLines: maxLines, alignment: alignment, runs: runs))
        canvas.restore()
    }
}
