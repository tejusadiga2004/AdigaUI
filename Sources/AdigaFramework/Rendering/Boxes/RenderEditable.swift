import AdigaFoundation
import AdigaGraphics

/// A render object that wants the local position of a pointer down that hits it. `AppRuntime` calls it for each hit
/// render object that conforms, so a text field can move its caret to the click.
public protocol LocalPointerDownHandler: AnyObject {
    /// Called on a pointer down inside the object, with the position in its own coordinates.
    func pointerDown(atLocalPosition position: Offset)
}

/// Lays out, paints and edits one line of text (Flutter's RenderEditable, single line). It draws the selection, the
/// text, and a caret while focused. A pointer down moves the caret to the click.
///
/// The text does not wrap. When it is wider than the box, the box scrolls so the caret stays visible. Not yet: a
/// blinking caret, vertical text, and composition for input methods.
public final class RenderEditable: RenderBox, LocalPointerDownHandler {
    /// Width used to measure the text on one line.
    static let unboundedWidth = 1_000_000.0
    /// Width of the caret, in logical points.
    static let caretWidth = 1.5
    /// Background of the selected text.
    static let selectionColor = Color(value: 0x6642_A5F5)

    /// The text and selection shown.
    public var value: TextEditingValue {
        didSet {
            if oldValue != value {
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

    /// Whether the field has keyboard focus. The caret shows only while it does.
    public var focused: Bool {
        didSet {
            if oldValue != focused {
                markNeedsPaint()
            }
        }
    }

    /// The controller that a pointer down writes the caret position to.
    public var controller: TextEditingController?

    /// The natural width of the text on one line, from the last layout.
    private(set) var textWidth: Double = 0
    /// How far the text is scrolled left so the caret stays visible, from the last layout.
    private(set) var scrollX: Double = 0

    private var engine: any TextLayoutEngine {
        owner?.textLayout ?? ApproximateTextLayout()
    }

    /// Creates a field box.
    public init(value: TextEditingValue, style: TextStyle, focused: Bool) {
        self.value = value
        self.style = style
        self.focused = focused
        super.init()
    }

    public override func performLayout(constraints: BoxConstraints) -> Size {
        let natural = engine.layout(value.text, style: style, maxWidth: Self.unboundedWidth)
        textWidth = natural.width
        let proposed = Size(
            width: constraints.maxWidth.isFinite ? constraints.maxWidth : natural.width + Self.caretWidth,
            height: natural.height)
        let size = constraints.constrain(proposed)

        let visible = size.width - Self.caretWidth
        let caret = caretX(atCharacter: value.extent)
        var x = scrollX
        if caret - x > visible {
            x = caret - visible
        }
        if caret - x < 0 {
            x = caret
        }
        scrollX = Swift.min(Swift.max(x, 0), Swift.max(natural.width - visible, 0))
        return size
    }

    /// Hit tests like `RenderPointerListener`: this box is in the path when the position is inside it.
    public override func hitTest(_ result: inout HitTestResult, position: Offset) -> Bool {
        guard Rect.fromOriginSize(.zero, size).contains(position) else {
            return false
        }
        _ = hitTestChildren(&result, position: position)
        result.add(HitTestEntry(target: self, localPosition: position))
        return true
    }

    /// Moves the caret to the character boundary nearest the click, and writes it to the controller.
    public func pointerDown(atLocalPosition position: Offset) {
        guard let controller else { return }
        // Capture plain values, not `self`: the closure runs on the main actor, which owns the controller.
        let textStyle = style
        let textEngine = engine
        let x = position.dx + scrollX
        MainActor.assumeIsolated {
            let current = controller.value
            let utf16 = textEngine.utf16Offset(current.text, style: textStyle, atX: x)
            let offset = current.characterOffset(utf16: utf16)
            controller.value = TextEditingValue(text: current.text, caret: offset)
        }
    }

    public override func paint(into canvas: inout Canvas, offset: Offset) {
        canvas.save()
        canvas.translate(offset)
        canvas.clipRect(Rect.fromOriginSize(.zero, size))
        canvas.translate(Offset(dx: -scrollX, dy: 0))
        if !value.isCollapsed {
            let selection = value.selection
            let left = caretX(atCharacter: selection.lowerBound)
            let right = caretX(atCharacter: selection.upperBound)
            canvas.drawRect(Rect.fromLTWH(left, 0, right - left, size.height), Paint(color: Self.selectionColor))
        }
        if !value.text.isEmpty {
            canvas.drawText(TextRun(text: value.text, style: style, width: textWidth + 1, height: size.height))
        }
        if focused && value.isCollapsed {
            let x = caretX(atCharacter: value.extent)
            canvas.drawRect(Rect.fromLTWH(x, 0, Self.caretWidth, size.height), Paint(color: style.color))
        }
        canvas.restore()
    }

    /// The x of the caret before character `offset`, in the box's unscrolled coordinates.
    private func caretX(atCharacter offset: Int) -> Double {
        engine.caretX(value.text, style: style, utf16Offset: value.utf16Offset(ofCharacter: offset))
    }
}
