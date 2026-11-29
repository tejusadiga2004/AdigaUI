import AdigaFoundation
import AdigaGraphics

#if os(macOS) || os(Windows)
import CSkia
#endif

/// Text measurement and drawing through SkParagraph (E12-S2). On macOS the shim draws text with the CoreText font
/// manager. Other platforms have no text shim yet, so measurement falls back to `ApproximateTextLayout` and
/// `SkiaBackend` draws no text there.
public struct SkiaTextLayout: TextLayoutEngine {
    /// Creates the engine.
    public init() {}

    public func layout(_ text: String, style: TextStyle, maxWidth: Double, maxLines: Int?) -> TextLayoutResult {
        if let measured = SkiaText.measure(text, style: style, maxWidth: maxWidth, maxLines: maxLines) {
            return measured
        }
        return ApproximateTextLayout().layout(text, style: style, maxWidth: maxWidth, maxLines: maxLines)
    }

    public func caretX(_ text: String, style: TextStyle, utf16Offset: Int) -> Double {
        if let x = SkiaText.caretX(text, style: style, utf16Offset: utf16Offset) {
            return x
        }
        return ApproximateTextLayout().caretX(text, style: style, utf16Offset: utf16Offset)
    }

    public func utf16Offset(_ text: String, style: TextStyle, atX x: Double) -> Int {
        if let offset = SkiaText.utf16Offset(text, style: style, atX: x) {
            return offset
        }
        return ApproximateTextLayout().utf16Offset(text, style: style, atX: x)
    }
}

/// The C calls behind `SkiaTextLayout` and `SkiaBackend`'s `drawText`. Swift passes UTF-8 bytes and C strings only.
enum SkiaText {
    /// Measures `text` wrapped at `maxWidth`. Returns nil when the shim cannot (not built, or it rejects the input).
    static func measure(_ text: String, style: TextStyle, maxWidth: Double, maxLines: Int?) -> TextLayoutResult? {
        #if os(macOS) || os(Windows)
        guard maxWidth > 0, maxWidth.isFinite, style.fontSize > 0 else { return nil }
        // Clamp unbounded widths; Skia lays out in floats.
        let width = Float(Swift.min(maxWidth, 1_000_000))
        let bytes = Array(text.utf8)
        var outWidth: Float = 0
        var outHeight: Float = 0
        var outLines: Int32 = 0
        let code = bytes.withUnsafeBufferPointer { buffer in
            withOptionalCString(style.fontFamily) { family in
                adiga_skia_measure_text(
                    buffer.baseAddress.map { UnsafeRawPointer($0).assumingMemoryBound(to: CChar.self) },
                    Int32(buffer.count), family, Float(style.fontSize), Int32(style.weight.value),
                    style.italic ? 1 : 0, width, &outWidth, &outHeight, &outLines,
                    Int32(maxLines.map { Swift.max($0, 0) } ?? 0), 0)
            }
        }
        guard code == 0 else { return nil }
        // Empty text has no line, and Skia reports its longest line as the lowest float. Report zero width for it.
        let longestLine = outLines > 0 ? Double(outWidth) : 0
        return TextLayoutResult(width: longestLine, height: Double(outHeight), lineCount: Int(outLines))
        #else
        return nil
        #endif
    }

    #if os(macOS) || os(Windows)
    /// Draws `run` with its top-left corner at the canvas origin. Returns false when the shim rejects the call.
    @discardableResult
    static func draw(_ run: TextRun, on canvas: OpaquePointer) -> Bool {
        guard run.width > 0, run.width.isFinite, run.style.fontSize > 0 else { return false }
        let bytes = Array(run.text.utf8)
        let color = run.style.color
        let code = bytes.withUnsafeBufferPointer { buffer in
            withOptionalCString(run.style.fontFamily) { family in
                adiga_skia_draw_text(
                    canvas,
                    buffer.baseAddress.map { UnsafeRawPointer($0).assumingMemoryBound(to: CChar.self) },
                    Int32(buffer.count), family, Float(run.style.fontSize), Int32(run.style.weight.value),
                    run.style.italic ? 1 : 0, color.red, color.green, color.blue, color.alpha,
                    Float(Swift.min(run.width, 1_000_000)),
                    Int32(run.maxLines.map { Swift.max($0, 0) } ?? 0), alignmentCode(run.alignment))
            }
        }
        return code == 0
    }
    #endif

    /// The shim's code for an alignment: 0 start, 1 centre, 2 end.
    static func alignmentCode(_ alignment: TextAlignment) -> Int32 {
        switch alignment {
        case .start: return 0
        case .center: return 1
        case .end: return 2
        }
    }

    /// The caret x for the UTF-16 offset in single-line text, or nil when the shim cannot measure it.
    static func caretX(_ text: String, style: TextStyle, utf16Offset: Int) -> Double? {
        #if os(macOS) || os(Windows)
        guard style.fontSize > 0 else { return nil }
        let bytes = Array(text.utf8)
        var x: Float = 0
        let code = bytes.withUnsafeBufferPointer { buffer in
            withOptionalCString(style.fontFamily) { family in
                adiga_skia_text_caret_x(
                    buffer.baseAddress.map { UnsafeRawPointer($0).assumingMemoryBound(to: CChar.self) },
                    Int32(buffer.count), family, Float(style.fontSize), Int32(style.weight.value),
                    style.italic ? 1 : 0, Int32(utf16Offset), &x)
            }
        }
        return code == 0 ? Double(x) : nil
        #else
        return nil
        #endif
    }

    /// The UTF-16 offset nearest to `x` in single-line text, or nil when the shim cannot measure it.
    static func utf16Offset(_ text: String, style: TextStyle, atX x: Double) -> Int? {
        #if os(macOS) || os(Windows)
        guard style.fontSize > 0, x.isFinite else { return nil }
        let bytes = Array(text.utf8)
        var offset: Int32 = 0
        let code = bytes.withUnsafeBufferPointer { buffer in
            withOptionalCString(style.fontFamily) { family in
                adiga_skia_text_offset_at_x(
                    buffer.baseAddress.map { UnsafeRawPointer($0).assumingMemoryBound(to: CChar.self) },
                    Int32(buffer.count), family, Float(style.fontSize), Int32(style.weight.value),
                    style.italic ? 1 : 0, Float(x), &offset)
            }
        }
        return code == 0 ? Int(offset) : nil
        #else
        return nil
        #endif
    }

    /// Passes `string` as a C string, or NULL for nil.
    private static func withOptionalCString<R>(_ string: String?, _ body: (UnsafePointer<CChar>?) -> R) -> R {
        guard let string else { return body(nil) }
        return string.withCString { body($0) }
    }
}
