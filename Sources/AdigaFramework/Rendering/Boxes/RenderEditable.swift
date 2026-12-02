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
/// Single-line by default: the text does not wrap, and when it is wider than the box the box scrolls so the caret stays
/// visible. Multi-line (`multiline`, Flutter's `maxLines` other than 1) wraps the text at the box's width, grows to
/// `maxLines` lines, and scrolls vertically so the caret stays visible. Up and Down move between lines through the
/// controller's `verticalMove`. A composition from an input method is drawn underlined at the caret. While focused, the
/// caret blinks every half second, using the owner's timers (`FrameTimers`); an edit or a focus change shows it at once
/// and restarts the blink. In multi-line text, a selection is drawn line by line.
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
                restartBlink()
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

    /// Whether the field has keyboard focus. The caret shows only while it does, and blinks while it does.
    public var focused: Bool {
        didSet {
            if oldValue != focused {
                if focused {
                    restartBlink()
                } else {
                    blinkGeneration += 1
                    caretVisible = true
                    markNeedsPaint()
                }
            }
        }
    }

    /// Whether the caret is in the shown half of its blink. Always true when the timers are missing or the field has no
    /// focus.
    public private(set) var caretVisible = true
    private var blinkGeneration = 0

    /// Shows the caret, and starts the blink again from the shown half. Called on focus and on every edit.
    private func restartBlink() {
        caretVisible = true
        markNeedsPaint()
        blinkGeneration += 1
        guard focused else { return }
        scheduleBlink(generation: blinkGeneration)
    }

    private func scheduleBlink(generation: Int) {
        guard let timers = owner?.timers else { return }
        let ref = WeakRender(self)
        timers.after(.milliseconds(500)) {
            MainActor.assumeIsolated { ref.value?.blink(generation: generation) }
        }
    }

    /// Flips the caret and schedules the next flip, for as long as this blink is current.
    private func blink(generation: Int) {
        guard generation == blinkGeneration, focused else { return }
        caretVisible.toggle()
        markNeedsPaint()
        scheduleBlink(generation: generation)
    }

    /// The controller that a pointer down writes the caret position to.
    public var controller: TextEditingController?

    /// The text an input method is composing, drawn at the caret and underlined. Nil when nothing is composing.
    public var composition: String? {
        didSet {
            if oldValue != composition {
                markNeedsLayout()
            }
        }
    }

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
        // A field that is focused when it first appears has no focus change to start its blink, so start it here.
        if focused, blinkGeneration == 0, owner?.timers != nil {
            blinkGeneration = 1
            scheduleBlink(generation: blinkGeneration)
        }
        if multiline {
            return layoutMultiline(constraints)
        }
        let natural = engine.layout(shownText, style: style, maxWidth: Self.unboundedWidth)
        textWidth = natural.width
        let proposed = Size(
            width: constraints.maxWidth.isFinite ? constraints.maxWidth : natural.width + Self.caretWidth,
            height: natural.height)
        let size = constraints.constrain(proposed)

        let visible = size.width - Self.caretWidth
        let caret = shownCaretX()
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
        if multiline {
            let textStyle = style
            let textEngine = engine
            let width = wrapWidth
            let point = Offset(dx: position.dx, dy: position.dy + scrollY)
            MainActor.assumeIsolated {
                let current = controller.value
                let utf16 = textEngine.utf16Offset(current.text, style: textStyle, maxWidth: width, at: point)
                controller.value = TextEditingValue(text: current.text, caret: current.characterOffset(utf16: utf16))
            }
            return
        }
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
        if multiline {
            paintMultiline(into: &canvas, offset: offset)
            if focused {
                owner?.textInputRect = caretRectInWindow()
            }
            return
        }
        canvas.save()
        canvas.translate(offset)
        canvas.clipRect(Rect.fromOriginSize(.zero, size))
        canvas.translate(Offset(dx: -scrollX, dy: 0))
        if !isComposing && !value.isCollapsed {
            let selection = value.selection
            let left = caretX(atCharacter: selection.lowerBound)
            let right = caretX(atCharacter: selection.upperBound)
            canvas.drawRect(Rect.fromLTWH(left, 0, right - left, size.height), Paint(color: Self.selectionColor))
        }
        if !shownText.isEmpty {
            canvas.drawText(TextRun(text: shownText, style: style, width: textWidth + 1, height: size.height))
        }
        if isComposing {
            // The composition is underlined, so it reads as text that is not committed yet.
            let start = compositionStartUTF16
            let left = engine.caretX(shownText, style: style, utf16Offset: start)
            let right = engine.caretX(shownText, style: style, utf16Offset: start + compositionUTF16Count)
            canvas.drawRect(Rect.fromLTWH(left, size.height - 2, right - left, 1), Paint(color: style.color))
        }
        if focused && caretVisible && (isComposing || value.isCollapsed) {
            let x = shownCaretX()
            canvas.drawRect(Rect.fromLTWH(x, 0, Self.caretWidth, size.height), Paint(color: style.color))
        }
        if focused {
            owner?.textInputRect = caretRectInWindow()
        }
        canvas.restore()
    }

    /// The caret's rectangle in window coordinates: this box's position is the sum of its parents' offsets.
    private func caretRectInWindow() -> Rect {
        var x = 0.0
        var y = 0.0
        let lineHeight = engine.lineHeight(style)
        let local = multiline
            ? Rect.fromLTWH(caretPoint.dx, caretPoint.dy - scrollY, Self.caretWidth, lineHeight)
            : Rect.fromLTWH(shownCaretX() - scrollX, 0, Self.caretWidth, size.height)
        var node: RenderObject? = self
        while let current = node {
            if let parentData = current.parentData as? BoxParentData {
                x += parentData.offset.dx
                y += parentData.offset.dy
            }
            node = current.parent
        }
        return Rect.fromLTWH(x + local.left, y + local.top, local.width, local.height)
    }

    /// Whether the field wraps its text over several lines.
    public var multiline: Bool = false {
        didSet {
            if oldValue != multiline {
                markNeedsLayout()
            }
        }
    }

    /// The most lines a multi-line field shows before it scrolls, or nil for no limit. Ignored when single-line.
    public var maxLines: Int? {
        didSet {
            if oldValue != maxLines {
                markNeedsLayout()
            }
        }
    }

    /// The caret's top-left point in the wrapped text, from the last layout (multi-line only).
    private(set) var caretPoint = Offset.zero
    /// How far the wrapped text is scrolled up, so the caret stays visible (multi-line only).
    private(set) var scrollY: Double = 0
    /// The height of all the wrapped text, from the last layout (multi-line only).
    private(set) var contentHeight: Double = 0
    /// The width the text wraps at, from the last layout (multi-line only).
    private var wrapWidth: Double = 0

    /// Lays out the wrapped text and keeps the caret in view. Sets the size of a multi-line field.
    private func layoutMultiline(_ constraints: BoxConstraints) -> Size {
        let wrap = constraints.maxWidth.isFinite ? constraints.maxWidth : Self.unboundedWidth
        wrapWidth = wrap
        let laidOut = engine.layout(shownText, style: style, maxWidth: wrap, maxLines: nil)
        contentHeight = laidOut.height
        let lineHeight = engine.lineHeight(style)
        caretPoint = engine.caretPosition(shownText, style: style, maxWidth: wrap, utf16Offset: caretUTF16)
        var height = laidOut.height
        if let maxLines, maxLines > 0 {
            height = Swift.min(height, Double(maxLines) * lineHeight)
        }
        let width = constraints.maxWidth.isFinite ? constraints.maxWidth : laidOut.width + Self.caretWidth
        let size = constraints.constrain(Size(width: width, height: height))

        let visible = size.height
        var top = scrollY
        if caretPoint.dy + lineHeight - top > visible {
            top = caretPoint.dy + lineHeight - visible
        }
        if caretPoint.dy - top < 0 {
            top = caretPoint.dy
        }
        scrollY = Swift.min(Swift.max(top, 0), Swift.max(contentHeight - visible, 0))
        scrollX = 0
        textWidth = laidOut.width
        if let controller {
            let ref = WeakRender(self)
            MainActor.assumeIsolated {
                controller.verticalMove = { delta in
                    ref.value?.moveLine(delta) ?? false
                }
            }
        }
        return size
    }

    /// Moves the caret to the line above (`-1`) or below (`1`) its current place, keeping the column where it can.
    /// Writes the new caret to the controller. Returns true when the field is multi-line.
    @MainActor
    func moveLine(_ delta: Int) -> Bool {
        guard multiline, let controller else { return false }
        let current = controller.value
        let lineHeight = engine.lineHeight(style)
        let point = engine.caretPosition(
            current.text, style: style, maxWidth: wrapWidth,
            utf16Offset: current.utf16Offset(ofCharacter: current.extent))
        let target = Offset(dx: point.dx, dy: point.dy + Double(delta) * lineHeight + lineHeight / 2)
        let utf16 = engine.utf16Offset(current.text, style: style, maxWidth: wrapWidth, at: target)
        controller.value = TextEditingValue(text: current.text, caret: current.characterOffset(utf16: utf16))
        return true
    }

    /// The UTF-16 offset of the caret in the shown text, which includes any composition.
    private var caretUTF16: Int {
        isComposing ? compositionStartUTF16 + compositionUTF16Count : value.utf16Offset(ofCharacter: value.extent)
    }

    /// Paints the wrapped text, the selection line by line, and the caret, shifted up by the scroll.
    private func paintMultiline(into canvas: inout Canvas, offset: Offset) {
        canvas.save()
        canvas.translate(offset)
        canvas.clipRect(Rect.fromOriginSize(.zero, size))
        canvas.translate(Offset(dx: 0, dy: -scrollY))
        let lineHeight = engine.lineHeight(style)
        if !isComposing && !value.isCollapsed {
            let start = engine.caretPosition(
                value.text, style: style, maxWidth: wrapWidth,
                utf16Offset: value.utf16Offset(ofCharacter: value.selection.lowerBound))
            let end = engine.caretPosition(
                value.text, style: style, maxWidth: wrapWidth,
                utf16Offset: value.utf16Offset(ofCharacter: value.selection.upperBound))
            for rect in Self.selectionRects(from: start, to: end, lineHeight: lineHeight, width: wrapWidth) {
                canvas.drawRect(rect, Paint(color: Self.selectionColor))
            }
        }
        canvas.drawText(
            TextRun(text: shownText, style: style, width: wrapWidth, height: contentHeight, maxLines: nil))
        if isComposing {
            let start = compositionStartUTF16
            let from = engine.caretPosition(shownText, style: style, maxWidth: wrapWidth, utf16Offset: start)
            let to = engine.caretPosition(
                shownText, style: style, maxWidth: wrapWidth, utf16Offset: start + compositionUTF16Count)
            canvas.drawRect(
                Rect.fromLTWH(from.dx, to.dy + lineHeight - 2, Swift.max(to.dx - from.dx, 0), 1),
                Paint(color: style.color))
        }
        if focused && caretVisible && (isComposing || value.isCollapsed) {
            canvas.drawRect(
                Rect.fromLTWH(caretPoint.dx, caretPoint.dy, Self.caretWidth, lineHeight),
                Paint(color: style.color))
        }
        canvas.restore()
    }

    /// The rectangles that cover a selection from `start` to `end` (caret points, top-left of their lines). A selection
    /// on one line is one rectangle. Across lines, the first line runs to the right edge, the lines between run the full
    /// width, and the last line runs from the left edge to `end`.
    static func selectionRects(from start: Offset, to end: Offset, lineHeight: Double, width: Double) -> [Rect] {
        if start.dy == end.dy {
            return [Rect.fromLTWH(start.dx, start.dy, Swift.max(end.dx - start.dx, 0), lineHeight)]
        }
        var rects = [Rect.fromLTWH(start.dx, start.dy, Swift.max(width - start.dx, 0), lineHeight)]
        var y = start.dy + lineHeight
        while y < end.dy - 0.5 {
            rects.append(Rect.fromLTWH(0, y, width, lineHeight))
            y += lineHeight
        }
        rects.append(Rect.fromLTWH(0, end.dy, end.dx, lineHeight))
        return rects
    }

    /// Whether an input method is composing text here.
    private var isComposing: Bool {
        !(composition ?? "").isEmpty
    }

    private var compositionUTF16Count: Int {
        (composition ?? "").utf16.count
    }

    /// The UTF-16 offset in the value's text where the caret is, and where a composition is inserted.
    private var compositionStartUTF16: Int {
        value.utf16Offset(ofCharacter: value.extent)
    }

    /// The text drawn: the value's text, with any composition inserted at the caret.
    private var shownText: String {
        guard isComposing, let composition else { return value.text }
        let utf16 = Array(value.text.utf16)
        let caret = compositionStartUTF16
        return String(decoding: utf16[..<caret], as: UTF16.self) + composition
            + String(decoding: utf16[caret...], as: UTF16.self)
    }

    /// The caret's x in the shown text, unscrolled. While composing, the caret is after the composition.
    private func shownCaretX() -> Double {
        guard isComposing else { return caretX(atCharacter: value.extent) }
        return engine.caretX(shownText, style: style, utf16Offset: compositionStartUTF16 + compositionUTF16Count)
    }

    /// The x of the caret before character `offset`, in the box's unscrolled coordinates.
    private func caretX(atCharacter offset: Int) -> Double {
        engine.caretX(value.text, style: style, utf16Offset: value.utf16Offset(ofCharacter: offset))
    }
}
