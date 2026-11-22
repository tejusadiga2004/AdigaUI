import Testing

#if os(macOS) || os(Windows)
import CSkia

/// Input validation at the native boundary: malformed arrays are rejected, not read past their end.
@Suite struct SkiaShimValidationTests {
    private func withCanvas(_ body: (OpaquePointer) -> Void) {
        var pixels = [UInt8](repeating: 0, count: 4 * 4 * 4)
        pixels.withUnsafeMutableBufferPointer { buffer in
            guard let canvas = adiga_skia_canvas_create(buffer.baseAddress, 4, 4) else {
                Issue.record("adiga_skia_canvas_create returned nil")
                return
            }
            defer { adiga_skia_canvas_destroy(canvas) }
            body(canvas)
        }
    }

    @Test func clipRejectsContourCountsLargerThanPointCount() {
        withCanvas { canvas in
            let points: [Float] = [0, 0, 1, 1]  // two points
            let counts: [Int32] = [5]  // claims five
            points.withUnsafeBufferPointer { p in
                counts.withUnsafeBufferPointer { c in
                    #expect(adiga_skia_clip_polygons(canvas, p.baseAddress, c.baseAddress, 1, 2, 0) == -1)
                    #expect(adiga_skia_clip_polygons(canvas, p.baseAddress, c.baseAddress, 1, 5, 0) == 0)
                }
            }
        }
    }

    @Test func clipRejectsNegativeContourCount() {
        withCanvas { canvas in
            let points: [Float] = [0, 0, 1, 1]
            let counts: [Int32] = [-1]
            points.withUnsafeBufferPointer { p in
                counts.withUnsafeBufferPointer { c in
                    #expect(adiga_skia_clip_polygons(canvas, p.baseAddress, c.baseAddress, 1, 2, 0) == -1)
                }
            }
        }
    }

    @Test func drawPolygonsRejectsMismatchedCounts() {
        withCanvas { canvas in
            let points: [Float] = [0, 0, 4, 0, 4, 4]  // three points
            let counts: [Int32] = [9]
            let closed: [Int32] = [1]
            var paint = adiga_skia_paint()
            paint.style = Int32(ADIGA_SKIA_STYLE_FILL)
            paint.alpha = 255
            points.withUnsafeBufferPointer { p in
                counts.withUnsafeBufferPointer { c in
                    closed.withUnsafeBufferPointer { cl in
                        #expect(
                            adiga_skia_draw_polygons(
                                canvas, p.baseAddress, c.baseAddress, cl.baseAddress,
                                1, 3, 0, &paint) == -1)
                    }
                }
            }
        }
    }

    @Test func gradientRejectsShortColorOrStopArrays() {
        withCanvas { canvas in
            let colors: [UInt8] = [0, 0, 0, 255]  // one color; two stops need eight bytes
            let stops: [Float] = [0, 1]
            colors.withUnsafeBufferPointer { cb in
                stops.withUnsafeBufferPointer { sb in
                    var paint = adiga_skia_paint()
                    paint.style = Int32(ADIGA_SKIA_STYLE_FILL)
                    paint.alpha = 255
                    paint.shader = Int32(ADIGA_SKIA_SHADER_LINEAR)
                    paint.gradient_count = 2
                    paint.gradient_colors = cb.baseAddress
                    paint.gradient_colors_length = Int32(cb.count)
                    paint.gradient_stops = sb.baseAddress
                    paint.gradient_stops_length = Int32(sb.count)
                    #expect(adiga_skia_draw_rect(canvas, 0, 0, 4, 4, &paint) == -1)

                    // The same gradient with full-length arrays is accepted.
                    let fullColors: [UInt8] = [0, 0, 0, 255, 255, 255, 255, 255]
                    fullColors.withUnsafeBufferPointer { fc in
                        paint.gradient_colors = fc.baseAddress
                        paint.gradient_colors_length = Int32(fc.count)
                        #expect(adiga_skia_draw_rect(canvas, 0, 0, 4, 4, &paint) == 0)
                    }
                }
            }
        }
    }
}
#endif
