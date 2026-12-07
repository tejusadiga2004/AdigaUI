import AdigaFoundation
import AdigaGraphics

#if os(macOS) || os(Windows) || os(Linux)
import CSkia
#endif

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif os(Windows)
import ucrt
#endif

/// Text measurement and drawing through SkParagraph (E12-S2). The shim draws text with the platform font manager
/// (CoreText on macOS, DirectWrite on Windows, FontConfig on Linux). Where the shim is not built, measurement falls back
/// to `ApproximateTextLayout` and `SkiaBackend` draws no text.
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

    /// The caret in text wrapped at the width: the paragraph's own line geometry.
    public func caretPosition(_ text: String, style: TextStyle, maxWidth: Double, utf16Offset: Int) -> Offset {
        if let point = SkiaText.wrappedCaret(text, style: style, maxWidth: maxWidth, utf16Offset: utf16Offset) {
            return point
        }
        return ApproximateTextLayout().caretPosition(text, style: style, maxWidth: maxWidth, utf16Offset: utf16Offset)
    }

    /// The character boundary nearest to a point in text wrapped at the width.
    public func utf16Offset(_ text: String, style: TextStyle, maxWidth: Double, at point: Offset) -> Int {
        if let offset = SkiaText.wrappedOffset(text, style: style, maxWidth: maxWidth, at: point) {
            return offset
        }
        return ApproximateTextLayout().utf16Offset(text, style: style, maxWidth: maxWidth, at: point)
    }

    /// Lays the pieces out as one paragraph, each in its own style, so the widths and wrapping are exact.
    public func layoutRuns(_ runs: [StyledRun], maxWidth: Double, maxLines: Int?) -> TextLayoutResult {
        if let measured = SkiaText.measureSpans(runs, maxWidth: maxWidth, maxLines: maxLines) {
            return measured
        }
        return ApproximateTextLayout().layoutRuns(runs, maxWidth: maxWidth, maxLines: maxLines)
    }
}

/// The C calls behind `SkiaTextLayout` and `SkiaBackend`'s `drawText`. Swift passes UTF-8 bytes and C strings only.
enum SkiaText {
    /// Measures `text` wrapped at `maxWidth`. Returns nil when the shim cannot (not built, or it rejects the input).
    static func measure(_ text: String, style: TextStyle, maxWidth: Double, maxLines: Int?) -> TextLayoutResult? {
        #if os(macOS) || os(Windows) || os(Linux)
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

    #if os(macOS) || os(Windows) || os(Linux)
    /// Lays the pieces out as one paragraph wrapped at `maxWidth`. Nil when the shim cannot.
    static func measureSpans(_ runs: [StyledRun], maxWidth: Double, maxLines: Int?) -> TextLayoutResult? {
        guard maxWidth > 0, maxWidth.isFinite, !runs.isEmpty else { return nil }
        let width = Float(Swift.min(maxWidth, 1_000_000))
        var outWidth: Float = 0
        var outHeight: Float = 0
        var outLines: Int32 = 0
        let code = withSpanBuffer(runs) { spans, count in
            adiga_skia_measure_spans(
                spans, count, width, &outWidth, &outHeight, &outLines,
                Int32(maxLines.map { Swift.max($0, 0) } ?? 0), 0)
        }
        guard code == 0 else { return nil }
        let longestLine = outLines > 0 ? Double(outWidth) : 0
        return TextLayoutResult(width: longestLine, height: Double(outHeight), lineCount: Int(outLines))
    }

    /// Draws the pieces of a rich run as one paragraph. Returns false when the shim rejects the call.
    @discardableResult
    static func drawSpans(_ run: TextRun, on canvas: OpaquePointer) -> Bool {
        guard run.width > 0, run.width.isFinite, !run.runs.isEmpty else { return false }
        let width = Float(Swift.min(run.width, 1_000_000))
        let maxLines = Int32(run.maxLines.map { Swift.max($0, 0) } ?? 0)
        let align = alignmentCode(run.alignment)
        let code = withSpanBuffer(run.runs) { spans, count in
            adiga_skia_draw_spans(canvas, spans, count, width, maxLines, align)
        }
        return code == 0
    }

    /// Passes the pieces to the shim as one array of spans. The text bytes and the family names are copied into buffers
    /// that live for the call. Returns -1 when there are no pieces.
    static func withSpanBuffer(
        _ runs: [StyledRun], _ body: (UnsafePointer<adiga_skia_span>, Int32) -> Int32
    ) -> Int32 {
        guard !runs.isEmpty else { return -1 }
        var text: [UInt8] = []
        var offsets: [Int] = []
        var lengths: [Int32] = []
        for run in runs {
            offsets.append(text.count)
            let bytes = Array(run.text.utf8)
            lengths.append(Int32(bytes.count))
            text += bytes
        }
        let families: [UnsafeMutablePointer<CChar>?] = runs.map { run -> UnsafeMutablePointer<CChar>? in
            guard let family = run.style.fontFamily else { return nil }
            return strdup(family)
        }
        defer {
            for family in families {
                free(family)
            }
        }
        return text.withUnsafeBufferPointer { buffer -> Int32 in
            var spans: [adiga_skia_span] = []
            for (index, run) in runs.enumerated() {
                let base = buffer.baseAddress.map { UnsafeRawPointer($0 + offsets[index]).assumingMemoryBound(to: CChar.self) }
                let color = run.style.color
                spans.append(
                    adiga_skia_span(
                        utf8: base, length: lengths[index], family: UnsafePointer(families[index]),
                        size: Float(run.style.fontSize), weight: Int32(run.style.weight.value),
                        italic: run.style.italic ? 1 : 0, r: color.red, g: color.green, b: color.blue,
                        a: color.alpha))
            }
            return spans.withUnsafeBufferPointer { body($0.baseAddress!, Int32($0.count)) }
        }
    }

    /// The caret's point in wrapped text. Nil when the shim cannot measure it.
    static func wrappedCaret(_ text: String, style: TextStyle, maxWidth: Double, utf16Offset: Int) -> Offset? {
        guard maxWidth > 0, maxWidth.isFinite, style.fontSize > 0 else { return nil }
        let bytes = Array(text.utf8)
        var x: Float = 0
        var y: Float = 0
        let code = bytes.withUnsafeBufferPointer { buffer in
            withOptionalCString(style.fontFamily) { family in
                adiga_skia_text_wrapped_caret(
                    buffer.baseAddress.map { UnsafeRawPointer($0).assumingMemoryBound(to: CChar.self) },
                    Int32(buffer.count), family, Float(style.fontSize), Int32(style.weight.value),
                    style.italic ? 1 : 0, Float(Swift.min(maxWidth, 1_000_000)), Int32(utf16Offset), &x, &y)
            }
        }
        guard code == 0 else { return nil }
        return Offset(dx: Double(x), dy: Double(y))
    }

    /// The UTF-16 offset nearest a point in wrapped text. Nil when the shim cannot measure it.
    static func wrappedOffset(_ text: String, style: TextStyle, maxWidth: Double, at point: Offset) -> Int? {
        guard maxWidth > 0, maxWidth.isFinite, style.fontSize > 0 else { return nil }
        let bytes = Array(text.utf8)
        var offset: Int32 = 0
        let code = bytes.withUnsafeBufferPointer { buffer in
            withOptionalCString(style.fontFamily) { family in
                adiga_skia_text_wrapped_offset(
                    buffer.baseAddress.map { UnsafeRawPointer($0).assumingMemoryBound(to: CChar.self) },
                    Int32(buffer.count), family, Float(style.fontSize), Int32(style.weight.value),
                    style.italic ? 1 : 0, Float(Swift.min(maxWidth, 1_000_000)), Float(point.dx), Float(point.dy),
                    &offset)
            }
        }
        guard code == 0 else { return nil }
        return Int(offset)
    }

    /// Draws `run` with its top-left corner at the canvas origin. Returns false when the shim rejects the call.
    @discardableResult
    static func draw(_ run: TextRun, on canvas: OpaquePointer) -> Bool {
        if !run.runs.isEmpty {
            return drawSpans(run, on: canvas)
        }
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
    #else
    // No text shim on this platform: the callers above fall back to ApproximateTextLayout (measure) or draw nothing.
    static func measureSpans(_ runs: [StyledRun], maxWidth: Double, maxLines: Int?) -> TextLayoutResult? { nil }
    static func wrappedCaret(_ text: String, style: TextStyle, maxWidth: Double, utf16Offset: Int) -> Offset? { nil }
    static func wrappedOffset(_ text: String, style: TextStyle, maxWidth: Double, at point: Offset) -> Int? { nil }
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
        #if os(macOS) || os(Windows) || os(Linux)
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
        #if os(macOS) || os(Windows) || os(Linux)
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
