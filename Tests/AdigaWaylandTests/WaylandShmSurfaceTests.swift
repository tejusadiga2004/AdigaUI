#if os(Linux)
import AdigaRenderer
import AdigaWayland
import Testing

@Suite("Wayland shm surface")
struct WaylandShmSurfaceTests {
    @Test func premultipliesStraightAlphaInBGRAOrder() {
        // Two pixels: opaque red, and red at half alpha. Output is B, G, R, A per pixel, premultiplied.
        let framebuffer = Framebuffer(width: 2, height: 1, pixels: [255, 0, 0, 255, 255, 0, 0, 128])
        var out = [UInt8](repeating: 0, count: 8)
        out.withUnsafeMutableBytes { buffer in
            WaylandShmSurface.encodePremultipliedARGB(framebuffer, into: buffer.baseAddress!, stride: 8)
        }
        #expect(out == [0, 0, 255, 255, 0, 0, 128, 128])
    }

    @Test func premultiplyRoundsToNearest() {
        #expect(WaylandShmSurface.premultiply(255, 255) == 255)
        #expect(WaylandShmSurface.premultiply(255, 0) == 0)
        #expect(WaylandShmSurface.premultiply(200, 128) == 100)
        #expect(WaylandShmSurface.premultiply(0, 200) == 0)
    }

    @Test(.enabled(if: waylandCompositorAvailable()))
    func presentsFramesAndBuffersAreReleased() throws {
        let connection = try WaylandConnection()
        let window = try WaylandWindow(connection: connection, title: "shm test", width: 64, height: 48)
        let surface = WaylandShmSurface(connection: connection, window: window)
        let framebuffer = Framebuffer(width: 64, height: 48, pixels: [UInt8](repeating: 200, count: 64 * 48 * 4))

        // Roundtrip between frames so the compositor's releases arrive and the two buffers are reused.
        for _ in 0..<5 {
            surface.present(framebuffer)
            connection.roundtrip()
        }
        #expect(surface.committedFrames == 5)
        #expect(surface.droppedFrames == 0)
        #expect(surface.descriptor.width == 64)
        #expect(surface.descriptor.height == 48)
    }
}
#endif
