/// The text in a single-line editable field and where its selection is (Flutter's TextEditingValue, one line).
///
/// Offsets count characters (grapheme clusters). The selection runs between `anchor`, where it started, and `extent`,
/// where the caret is. When they are equal the selection is collapsed and the field shows a caret.
public struct TextEditingValue: Hashable, Sendable {
    /// The text in the field.
    public var text: String
    /// The character offset where the selection started.
    public private(set) var anchor: Int
    /// The character offset of the caret.
    public private(set) var extent: Int

    /// Creates a value. The caret goes to the end of `text` unless `caret` says otherwise.
    public init(text: String = "", caret: Int? = nil) {
        self.text = text
        let end = text.count
        let offset = Swift.min(Swift.max(caret ?? end, 0), end)
        anchor = offset
        extent = offset
    }

    /// The selected character range, from the lower offset to the higher one.
    public var selection: Range<Int> {
        Swift.min(anchor, extent)..<Swift.max(anchor, extent)
    }

    /// True when nothing is selected and the field shows a caret.
    public var isCollapsed: Bool { anchor == extent }

    /// Replaces the selection with `inserted` and puts the caret after it.
    public mutating func insert(_ inserted: String) {
        replaceSelection(with: inserted)
    }

    /// Deletes the selection, or the character before the caret when nothing is selected.
    public mutating func deleteBackward() {
        if isCollapsed {
            guard extent > 0 else { return }
            anchor = extent - 1
        }
        replaceSelection(with: "")
    }

    /// Deletes the selection, or the character after the caret when nothing is selected.
    public mutating func deleteForward() {
        if isCollapsed {
            guard extent < text.count else { return }
            anchor = extent + 1
        }
        replaceSelection(with: "")
    }

    /// Moves the caret by `delta` characters. With `extendSelection`, the anchor stays where it is. Without it, a
    /// selection collapses: a left move goes to its start and a right move to its end.
    public mutating func moveCaret(by delta: Int, extendSelection: Bool) {
        if !extendSelection && !isCollapsed {
            let edge = delta < 0 ? selection.lowerBound : selection.upperBound
            anchor = edge
            extent = edge
            return
        }
        let target = Swift.min(Swift.max(extent + delta, 0), text.count)
        extent = target
        if !extendSelection { anchor = target }
    }

    /// Moves the caret to the start of the text.
    public mutating func moveToStart(extendSelection: Bool) {
        extent = 0
        if !extendSelection { anchor = 0 }
    }

    /// Moves the caret to the end of the text.
    public mutating func moveToEnd(extendSelection: Bool) {
        extent = text.count
        if !extendSelection { anchor = text.count }
    }

    /// Selects all the text, with the caret at the end.
    public mutating func selectAll() {
        anchor = 0
        extent = text.count
    }

    /// The UTF-16 offset of the character offset `offset` in `text`. Text engines measure in UTF-16 units.
    public func utf16Offset(ofCharacter offset: Int) -> Int {
        let index = text.index(text.startIndex, offsetBy: Swift.min(Swift.max(offset, 0), text.count))
        return text.utf16.distance(from: text.utf16.startIndex, to: index)
    }

    /// The character offset of the UTF-16 offset `utf16`, rounded down to a character boundary.
    public func characterOffset(utf16 offset: Int) -> Int {
        let clamped = Swift.min(Swift.max(offset, 0), text.utf16.count)
        let index = String.Index(utf16Offset: clamped, in: text)
        return text.distance(from: text.startIndex, to: index)
    }

    private mutating func replaceSelection(with replacement: String) {
        let range = selection
        var characters = Array(text)
        characters.replaceSubrange(range, with: Array(replacement))
        text = String(characters)
        let caret = range.lowerBound + replacement.count
        anchor = caret
        extent = caret
    }
}
