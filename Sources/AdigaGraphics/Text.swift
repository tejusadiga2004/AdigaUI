import AdigaFoundation

/// A font weight on the 100 to 900 scale. 400 is normal and 700 is bold.
public struct FontWeight: Hashable, Sendable {
    /// The CSS-style weight, 100 to 900.
    public let value: Int

    /// Creates a weight, clamped to 100 through 900.
    public init(_ value: Int) {
        self.value = Swift.min(Swift.max(value, 100), 900)
    }

    public static let light = FontWeight(300)
    public static let normal = FontWeight(400)
    public static let medium = FontWeight(500)
    public static let semibold = FontWeight(600)
    public static let bold = FontWeight(700)
}

/// How a run of text is drawn: the font, its size, weight, slant and color.
///
/// A nil `fontFamily` means the platform's default font. Sizes are in logical points.
public struct TextStyle: Hashable, Sendable {
    /// The font family name, or nil for the platform default.
    public var fontFamily: String?
    /// The font size in logical points.
    public var fontSize: Double
    /// The font weight.
    public var weight: FontWeight
    /// Whether to use the italic face.
    public var italic: Bool
    /// The text color.
    public var color: Color

    /// Creates a text style. The defaults are the platform font at 14 points, normal weight, upright, black.
    public init(
        fontFamily: String? = nil,
        fontSize: Double = 14,
        weight: FontWeight = .normal,
        italic: Bool = false,
        color: Color = Color(value: 0xFF00_0000)
    ) {
        self.fontFamily = fontFamily
        self.fontSize = fontSize
        self.weight = weight
        self.italic = italic
        self.color = color
    }
}

/// A run of text laid out in a box `width` points wide. Backends draw it with its top-left corner at the current
/// origin, wrapping at `width`. `height` is the laid-out height, used for bounds and clips.
/// How the lines of a paragraph are placed across its width.
public enum TextAlignment: Hashable, Sendable {
    /// Lines start at the leading edge (left in left-to-right text).
    case start
    /// Lines are centred.
    case center
    /// Lines end at the trailing edge.
    case end
}

public struct TextRun: Hashable, Sendable {
    /// The characters to draw. Line breaks in the text start new lines.
    public var text: String
    /// How to draw the text.
    public var style: TextStyle
    /// The width the text wraps at, in logical points.
    public var width: Double
    /// The laid-out height in logical points.
    public var height: Double
    /// The most lines to draw, or nil for no limit. Text past the last line is replaced by an ellipsis.
    public var maxLines: Int?
    /// How the lines are placed across `width`.
    public var alignment: TextAlignment
    /// The styled pieces of a rich paragraph (`TextSpan`). Empty for plain text, which is drawn with `text` and `style`.
    /// When set, `text` is the pieces' text joined, and the pieces are laid out and drawn together.
    public var runs: [StyledRun]

    /// Creates a run.
    public init(
        text: String, style: TextStyle, width: Double, height: Double,
        maxLines: Int? = nil, alignment: TextAlignment = .start, runs: [StyledRun] = []
    ) {
        self.text = text
        self.style = style
        self.width = width
        self.height = height
        self.maxLines = maxLines
        self.alignment = alignment
        self.runs = runs
    }
}

/// The measured size of a laid-out run of text.
public struct TextLayoutResult: Hashable, Sendable {
    /// The width of the longest line, in logical points.
    public var width: Double
    /// The total height of all lines, in logical points.
    public var height: Double
    /// The number of lines, at least 1 for non-empty text.
    public var lineCount: Int

    /// Creates a result.
    public init(width: Double, height: Double, lineCount: Int) {
        self.width = width
        self.height = height
        self.lineCount = lineCount
    }
}

/// Measures text for a given wrap width. Backends that can shape text (Skia) implement it with the real font; the
/// approximate engine below does not need a backend.
public protocol TextLayoutEngine: Sendable {
    /// Lays out `text` in `style`, wrapping at `maxWidth`, showing at most `maxLines` lines (nil for no limit), and
    /// returns its size. Text past the last line is replaced by an ellipsis.
    func layout(_ text: String, style: TextStyle, maxWidth: Double, maxLines: Int?) -> TextLayoutResult

    /// Lays out styled pieces as one paragraph, wrapped at `maxWidth` and limited to `maxLines` (nil for no limit).
    func layoutRuns(_ runs: [StyledRun], maxWidth: Double, maxLines: Int?) -> TextLayoutResult

    /// The caret's top-left point, in text wrapped at `maxWidth`, before the UTF-16 unit `utf16Offset`. The y is the top
    /// of the caret's line.
    func caretPosition(_ text: String, style: TextStyle, maxWidth: Double, utf16Offset: Int) -> Offset

    /// The UTF-16 offset of the character boundary nearest to `point`, in text wrapped at `maxWidth`. The y picks the line.
    func utf16Offset(_ text: String, style: TextStyle, maxWidth: Double, at point: Offset) -> Int

    /// The height of one line of text in `style`.
    func lineHeight(_ style: TextStyle) -> Double

    /// The x position, in one line of `text`, of the caret before the UTF-16 unit `utf16Offset`. Offsets fall on
    /// character boundaries.
    func caretX(_ text: String, style: TextStyle, utf16Offset: Int) -> Double

    /// The UTF-16 offset of the character boundary nearest to `x` in one line of `text`.
    func utf16Offset(_ text: String, style: TextStyle, atX x: Double) -> Int
}

extension TextLayoutEngine {
    /// Lays out `text` with no line limit.
    public func layout(_ text: String, style: TextStyle, maxWidth: Double) -> TextLayoutResult {
        layout(text, style: style, maxWidth: maxWidth, maxLines: nil)
    }

    /// The default for engines that cannot style spans: the joined text, measured in the first piece's style. That is an
    /// estimate when the pieces differ in size, so backends that can style spans override this.
    public func layoutRuns(_ runs: [StyledRun], maxWidth: Double, maxLines: Int?) -> TextLayoutResult {
        let text = runs.map(\.text).joined()
        return layout(text, style: runs.first?.style ?? TextStyle(), maxWidth: maxWidth, maxLines: maxLines)
    }

    /// The default for engines without wrapped geometry: the caret on a single line, at the start of the line.
    public func caretPosition(_ text: String, style: TextStyle, maxWidth: Double, utf16Offset: Int) -> Offset {
        Offset(dx: caretX(text, style: style, utf16Offset: utf16Offset), dy: 0)
    }

    /// The default for engines without wrapped geometry: the boundary nearest the x of `point`, on one line.
    public func utf16Offset(_ text: String, style: TextStyle, maxWidth: Double, at point: Offset) -> Int {
        utf16Offset(text, style: style, atX: point.dx)
    }

    /// The default line height: the font size times 1.2.
    public func lineHeight(_ style: TextStyle) -> Double {
        style.fontSize * 1.2
    }
}

/// A text engine that estimates each glyph as 0.55 times the font size wide and lines as 1.2 times the font size
/// tall. It wraps at spaces and at line breaks. Used when the backend cannot measure text (headless tests, the
/// software backend). Real fonts give different widths.
public struct ApproximateTextLayout: TextLayoutEngine {
    /// Glyph width as a fraction of the font size.
    public static let glyphWidthFactor = 0.55
    /// Line height as a fraction of the font size.
    public static let lineHeightFactor = 1.2

    /// Creates the engine.
    public init() {}

    public func caretX(_ text: String, style: TextStyle, utf16Offset: Int) -> Double {
        let prefix = String(decoding: Array(text.utf16.prefix(Swift.max(utf16Offset, 0))), as: UTF16.self)
        return Double(prefix.count) * style.fontSize * Self.glyphWidthFactor
    }

    public func utf16Offset(_ text: String, style: TextStyle, atX x: Double) -> Int {
        let glyph = style.fontSize * Self.glyphWidthFactor
        let count = Swift.min(Swift.max(Int((x / glyph).rounded()), 0), text.count)
        let index = text.index(text.startIndex, offsetBy: count)
        return text.utf16.distance(from: text.utf16.startIndex, to: index)
    }

    /// The character index where each wrapped line starts, for text wrapped at `maxWidth`. It follows `layout`: words
    /// wrap at spaces, and each line break in the text starts a line.
    func lineStarts(_ text: String, style: TextStyle, maxWidth: Double) -> [Int] {
        let glyph = style.fontSize * Self.glyphWidthFactor
        let characters = Array(text)
        var starts = [0]
        var paragraphStart = 0
        var paragraphIndex = 0
        for paragraph in text.split(separator: "\n", omittingEmptySubsequences: false) {
            if paragraphIndex > 0 {
                starts.append(paragraphStart)
            }
            var current = 0
            var wordStart = paragraphStart
            var index = paragraphStart
            for word in paragraph.split(separator: " ", omittingEmptySubsequences: false) {
                let wordLength = word.count
                let needed = current == 0 ? wordLength : current + 1 + wordLength
                if current > 0, Double(needed) * glyph > maxWidth {
                    starts.append(wordStart)
                    current = wordLength
                } else {
                    current = needed
                }
                index += wordLength + 1
                wordStart = index
            }
            paragraphStart += paragraph.count + 1
            paragraphIndex += 1
        }
        _ = characters
        return starts
    }

    public func caretPosition(_ text: String, style: TextStyle, maxWidth: Double, utf16Offset: Int) -> Offset {
        let characterIndex = characterIndex(text, utf16Offset: utf16Offset)
        let starts = lineStarts(text, style: style, maxWidth: maxWidth)
        let line = (starts.lastIndex { $0 <= characterIndex }) ?? 0
        let glyph = style.fontSize * Self.glyphWidthFactor
        return Offset(
            dx: Double(characterIndex - starts[line]) * glyph,
            dy: Double(line) * lineHeight(style))
    }

    public func utf16Offset(_ text: String, style: TextStyle, maxWidth: Double, at point: Offset) -> Int {
        let starts = lineStarts(text, style: style, maxWidth: maxWidth)
        let lineHeight = lineHeight(style)
        let line = Swift.min(Swift.max(Int((point.dy / lineHeight).rounded(.down)), 0), starts.count - 1)
        let glyph = style.fontSize * Self.glyphWidthFactor
        let lineEnd = line + 1 < starts.count ? starts[line + 1] : text.count
        let column = Swift.min(Swift.max(Int((point.dx / glyph).rounded()), 0), lineEnd - starts[line])
        var characterIndex = starts[line] + column
        // A line break belongs to the line before it, so the position after it is not a place on the earlier line.
        if characterIndex > 0, line + 1 < starts.count, characterIndex >= starts[line + 1] {
            characterIndex = starts[line + 1] - 1
        }
        let index = text.index(text.startIndex, offsetBy: Swift.min(characterIndex, text.count))
        return text.utf16.distance(from: text.utf16.startIndex, to: index)
    }

    public func lineHeight(_ style: TextStyle) -> Double {
        style.fontSize * Self.lineHeightFactor
    }

    /// The character index of the UTF-16 offset in `text`.
    private func characterIndex(_ text: String, utf16Offset: Int) -> Int {
        let prefix = String(decoding: Array(text.utf16.prefix(Swift.max(utf16Offset, 0))), as: UTF16.self)
        return prefix.count
    }

    public func layout(_ text: String, style: TextStyle, maxWidth: Double, maxLines: Int?) -> TextLayoutResult {
        let glyph = style.fontSize * Self.glyphWidthFactor
        let lineHeight = style.fontSize * Self.lineHeightFactor
        var lines: [Int] = []
        for paragraph in text.split(separator: "\n", omittingEmptySubsequences: false) {
            var current = 0
            for word in paragraph.split(separator: " ", omittingEmptySubsequences: false) {
                let wordLength = word.count
                let needed = current == 0 ? wordLength : current + 1 + wordLength
                if current > 0, Double(needed) * glyph > maxWidth {
                    lines.append(current)
                    current = wordLength
                } else {
                    current = needed
                }
            }
            lines.append(current)
        }
        if text.isEmpty { lines = [0] }
        if let limit = maxLines, limit >= 1, lines.count > limit {
            lines = Array(lines.prefix(limit))
        }
        let longest = lines.max() ?? 0
        return TextLayoutResult(
            width: Double(longest) * glyph,
            height: Double(lines.count) * lineHeight,
            lineCount: lines.count)
    }
}
