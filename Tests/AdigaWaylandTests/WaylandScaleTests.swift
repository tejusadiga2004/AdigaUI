#if os(Linux)
import AdigaRenderer
import AdigaWayland
import Testing

@Suite("Wayland scale rules")
@MainActor
struct WaylandScaleRuleTests {
    @Test func preferredScaleIsInExactly120ths() {
        #expect(WaylandScaleRules.scale(fromPreferred: 120) == 1)
        #expect(WaylandScaleRules.scale(fromPreferred: 180) == 1.5)
        #expect(WaylandScaleRules.scale(fromPreferred: 240) == 2)
        #expect(WaylandScaleRules.scale(fromPreferred: 0) == 1)
    }

    @Test func logicalSizeRoundsToTheNearestPoint() {
        #expect(WaylandScaleRules.logicalSize(pixels: 96, scale: 1.5) == 64)
        #expect(WaylandScaleRules.logicalSize(pixels: 128, scale: 2) == 64)
        #expect(WaylandScaleRules.logicalSize(pixels: 100, scale: 1.5) == 67)
        #expect(WaylandScaleRules.logicalSize(pixels: 96, scale: 1) == 96)
    }

    /// The three scales of the E17-S3-T3 matrix. A logical size drawn at each scale gives device pixels that map back to
    /// the same logical size.
    @Test func scaleMatrixRoundTripsAt100150And200Percent() {
        for (preferred, scale) in [(UInt32(120), 1.0), (180, 1.5), (240, 2.0)] {
            #expect(WaylandScaleRules.scale(fromPreferred: preferred) == scale)
            for logical in [320, 480, 360] {
                let pixels = Int((Double(logical) * scale).rounded())
                #expect(WaylandScaleRules.logicalSize(pixels: pixels, scale: scale) == logical)
            }
        }
    }

    /// The framebuffer is in device pixels: a window of 480 × 320 points at 200% is 960 × 640 pixels.
    @Test func pixelSizeScalesLogicalPointsToDevicePixels() {
        #expect(WaylandScaleRules.pixelSize(logical: 480, scale: 2) == 960)
        #expect(WaylandScaleRules.pixelSize(logical: 320, scale: 1.5) == 480)
        #expect(WaylandScaleRules.pixelSize(logical: 636, scale: 1) == 636)
        #expect(WaylandScaleRules.pixelSize(logical: 0, scale: 2) == 1)
    }

    @Test func logicalSizeIsAtLeastOnePoint() {
        #expect(WaylandScaleRules.logicalSize(pixels: 1, scale: 4) == 1)
        #expect(WaylandScaleRules.logicalSize(pixels: 0, scale: 1) == 1)
    }
}

@Suite("Wayland scaled presentation", .enabled(if: waylandCompositorAvailable()))
@MainActor
struct WaylandScaledPresentationTests {
    @Test func presentsAtDeviceScaleAndReportsIt() throws {
        let connection = try WaylandConnection()
        let window = try WaylandWindow(connection: connection, title: "scale test", width: 64, height: 48)
        let surface = WaylandShmSurface(connection: connection, window: window)
        // Draw at the window's scale: 64x48 logical points become device pixels.
        let width = Int((64 * window.scale).rounded())
        let height = Int((48 * window.scale).rounded())
        let framebuffer = Framebuffer(
            width: width, height: height, pixels: [UInt8](repeating: 128, count: width * height * 4))

        for _ in 0..<2 {
            surface.present(framebuffer)
            connection.roundtrip()
        }
        #expect(surface.committedFrames == 2)
        #expect(surface.droppedFrames == 0)
        #expect(surface.descriptor.scale == window.scale)
        #expect(window.scale > 0)
    }
}
#endif
