#if os(Linux)
/// Scale conversions for Wayland windows (E17-S1-T7). Kept apart from the window so they can be tested without a
/// compositor.
public enum WaylandScaleRules {
    /// The scale for a `wp_fractional_scale_v1.preferred_scale` value. The protocol sends the scale in 120ths: 120 is
    /// 1.0, 180 is 1.5, 240 is 2.0. A value of 0 is not a scale, so it gives 1.
    public static func scale(fromPreferred value: UInt32) -> Double {
        value == 0 ? 1 : Double(value) / 120
    }

    /// The device-pixel size of `logical` points at `scale`, rounded to the nearest pixel and at least 1. The framebuffer
    /// is this size, so the runtime draws at device resolution.
    public static func pixelSize(logical: Int, scale: Double) -> Int {
        max(1, Int((Double(logical) * scale).rounded()))
    }

    /// The logical size of `pixels` device pixels at `scale`, rounded to the nearest whole point and at least 1.
    /// This is the destination size for `wp_viewport.set_destination`.
    public static func logicalSize(pixels: Int, scale: Double) -> Int {
        guard scale > 0 else { return max(1, pixels) }
        return max(1, Int((Double(pixels) / scale).rounded()))
    }
}
#endif
