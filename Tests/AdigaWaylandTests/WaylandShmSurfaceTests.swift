#if os(Linux)
import AdigaRenderer
import AdigaWayland
import Foundation
import Testing

@Suite("Wayland shm surface")
@MainActor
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

    /// Roundtrips until the compositor has released a buffer, for up to 2 s. Other tests share the compositor, so its
    /// releases can arrive later than one roundtrip. A dropped frame is only correct while every buffer is busy.
    private func waitForFreeBuffer(_ surface: WaylandShmSurface, _ connection: WaylandConnection) {
        let deadline = Date().addingTimeInterval(2)
        while !surface.hasFreeBuffer, Date() < deadline {
            connection.roundtrip()
            usleep(5_000)
        }
    }

    @Test(.enabled(if: waylandCompositorAvailable()))
    func presentsFramesAndBuffersAreReleased() throws {
        let connection = try WaylandConnection()
        let window = try WaylandWindow(connection: connection, title: "shm test", width: 64, height: 48)
        let surface = WaylandShmSurface(connection: connection, window: window)
        let framebuffer = Framebuffer(width: 64, height: 48, pixels: [UInt8](repeating: 200, count: 64 * 48 * 4))

        // Roundtrip between frames so the compositor's releases arrive and the two buffers are reused.
        for _ in 0..<5 {
            waitForFreeBuffer(surface, connection)
            surface.present(framebuffer)
            connection.roundtrip()
        }
        #expect(surface.committedFrames == 5)
        #expect(surface.droppedFrames == 0)
        #expect(surface.descriptor.width == 64)
        #expect(surface.descriptor.height == 48)
    }

    @Test(.enabled(if: waylandCompositorAvailable()))
    func followsANewFramebufferSizeWithoutDropping() throws {
        // A resize changes the size of the framebuffer the host draws. The surface gets a new pool at that size.
        let connection = try WaylandConnection()
        let window = try WaylandWindow(connection: connection, title: "shm resize test", width: 64, height: 48)
        let surface = WaylandShmSurface(connection: connection, window: window)

        let small = Framebuffer(width: 64, height: 48, pixels: [UInt8](repeating: 200, count: 64 * 48 * 4))
        let large = Framebuffer(width: 96, height: 60, pixels: [UInt8](repeating: 90, count: 96 * 60 * 4))
        for _ in 0..<2 {
            waitForFreeBuffer(surface, connection)
            surface.present(small)
            connection.roundtrip()
        }
        for _ in 0..<2 {
            waitForFreeBuffer(surface, connection)
            surface.present(large)
            connection.roundtrip()
        }
        #expect(surface.committedFrames == 4)
        #expect(surface.droppedFrames == 0)
        #expect(surface.descriptor.width == 96)
        #expect(surface.descriptor.height == 60)
    }
}
#endif
