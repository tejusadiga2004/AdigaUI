// SkiaImageCodec: decodes encoded image bytes (PNG, JPEG, WebP, GIF, BMP, ICO) with Skia (E10-S1-T6).
//
// Two C calls: the size call reads the dimensions, then the decode call writes RGBA8 straight into a buffer of the
// caller's size. On non-macOS platforms this file compiles to nothing, like `SkiaMetalRenderer.swift`.

#if os(macOS) || os(Windows) || os(Linux)
import AdigaGraphics
import CSkia

public enum SkiaImageCodec {
    /// Decodes PNG, JPEG, WebP, GIF, BMP or ICO bytes. Returns nil if Skia cannot decode them.
    public static func decode(_ data: [UInt8]) -> RasterImage? {
        guard !data.isEmpty else { return nil }

        var width: Int32 = 0
        var height: Int32 = 0
        let sized = data.withUnsafeBufferPointer { bytes in
            adiga_skia_decode_image_size(bytes.baseAddress, bytes.count, &width, &height)
        }
        guard sized == 0, width > 0, height > 0 else { return nil }

        let w = Int(width)
        let h = Int(height)
        // w * 4 * h, checked so a corrupt header cannot overflow the allocation size.
        let (byteCount, overflow) = (w * 4).multipliedReportingOverflow(by: h)
        guard !overflow else { return nil }

        var rgba = [UInt8](repeating: 0, count: byteCount)
        let status = data.withUnsafeBufferPointer { bytes in
            rgba.withUnsafeMutableBufferPointer { out in
                adiga_skia_decode_image(bytes.baseAddress, bytes.count, out.baseAddress, out.count)
            }
        }
        guard status == 0, rgba.count == w * h * 4 else { return nil }

        return RasterImage(width: w, height: h, rgba: rgba)
    }
}
#endif
