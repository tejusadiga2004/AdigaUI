#if canImport(AppKit)
import AppKit
import AdigaFoundation
import AdigaGraphics
import AdigaRenderer
import AdigaSkia
@testable import AdigaMacOS
import Metal
import QuartzCore
import Testing

@Suite("Metal surface resize (E10-S2-T4)")
@MainActor
struct MetalSurfaceTests {
    private let white = Color(value: 0xFFFF_FFFF)

    /// A Metal surface over a fresh layer, or `nil` after recording an issue when Metal is unavailable.
    private func makeSurface() -> (surface: MetalSurface, layer: CAMetalLayer)? {
        guard let device = MTLCreateSystemDefaultDevice(),
            let queue = device.makeCommandQueue(),
            let renderer = SkiaMetalRenderer(device: device, queue: queue)
        else {
            Issue.record("Metal or Skia's Metal renderer is unavailable on this machine")
            return nil
        }
        let layer = CAMetalLayer()
        layer.device = device
        layer.pixelFormat = .bgra8Unorm
        layer.framebufferOnly = true
        let descriptor = NativeSurfaceDescriptor(kind: .metalLayer, width: 320, height: 200)
        return (MetalSurface(layer: layer, queue: queue, renderer: renderer, descriptor: descriptor), layer)
    }

    @Test func presentFollowsTheRequestedDrawableSize() {
        guard let made = makeSurface() else { return }
        made.surface.present(picture: Picture(commands: []), width: 320, height: 200, background: white)
        #expect(made.layer.drawableSize == CGSize(width: 320, height: 200))

        made.surface.present(picture: Picture(commands: []), width: 480, height: 240, background: white)
        #expect(made.layer.drawableSize == CGSize(width: 480, height: 240))
    }

    @Test func zeroSizeFramesAreSkippedAndKeepTheLastSize() {
        guard let made = makeSurface() else { return }
        made.surface.present(picture: Picture(commands: []), width: 320, height: 200, background: white)
        made.surface.present(picture: Picture(commands: []), width: 0, height: 0, background: white)
        made.surface.present(picture: Picture(commands: []), width: 0, height: 200, background: white)
        #expect(made.layer.drawableSize == CGSize(width: 320, height: 200))
        #expect(made.surface.stages.count == 1)
    }
}
#endif
