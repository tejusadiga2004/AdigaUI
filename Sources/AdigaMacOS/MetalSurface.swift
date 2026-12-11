#if canImport(AppKit)
import AppKit
import AdigaFoundation
import AdigaGraphics
import AdigaRenderer
import AdigaSkia
import Metal
import QuartzCore

/// Milliseconds spent in each stage of one presented Metal frame.
/// `drawableWaitMs` is `nextDrawable()`, `renderMs` is the Skia encode and submit, `commitMs` is the presenting command buffer.
public struct MetalFrameStages: Sendable {
    public let drawableWaitMs: Double
    public let renderMs: Double
    public let commitMs: Double
}

/// A `PictureSurface` that draws each picture on the GPU into the drawable of a `CAMetalLayer`.
///
/// Metal surfaces take pictures, not framebuffers: `AppRuntime` calls `present(picture:width:height:background:)`,
/// and `present(_:)` does nothing. The CPU path is `MacSurface`.
///
/// Main thread only. `AppRuntime` calls it from the main actor, and the layer's drawable pool is not thread-safe.
public final class MetalSurface: PictureSurface, @unchecked Sendable {
    public let descriptor: NativeSurfaceDescriptor
    let layer: CAMetalLayer
    let queue: any MTLCommandQueue
    let renderer: SkiaMetalRenderer

    init(
        layer: CAMetalLayer,
        queue: any MTLCommandQueue,
        renderer: SkiaMetalRenderer,
        descriptor: NativeSurfaceDescriptor
    ) {
        self.layer = layer
        self.queue = queue
        self.renderer = renderer
        self.descriptor = descriptor
    }

    /// Does nothing. Metal surfaces take pictures through `present(picture:width:height:background:)`.
    public func present(_ framebuffer: Framebuffer) {}

    /// Whether each frame is presented together with the Core Animation changes of the same pass (`CATransaction`),
    /// so a native layer beneath moves in the same frame as the hole cut for it. `MacWindow` turns it on when a native
    /// layer is attached. It costs the frame a wait until the GPU has scheduled the work.
    public var synchronizesWithLayerChanges = false

    /// Stage times of each presented frame, oldest first, for diagnosis. Main thread only.
    public private(set) var stages: [MetalFrameStages] = []

    /// Renders `picture` into the next drawable and presents it. Skips the frame when no drawable is free or rendering fails.
    /// `width` and `height` are device pixels. A zero-size frame, such as a window with no visible area, is skipped
    /// so the layer keeps its last drawable size. Main thread only.
    public func present(picture: AdigaGraphics.Picture, width: Int, height: Int, background: Color) {
        guard width > 0, height > 0 else { return }
        let clock = ContinuousClock()
        let start = clock.now
        let size = CGSize(width: width, height: height)
        if layer.drawableSize != size {
            layer.drawableSize = size
        }
        guard let drawable = layer.nextDrawable() else { return }
        let drawableReady = clock.now
        guard renderer.render(picture, background: background, into: drawable.texture) else { return }
        let rendered = clock.now
        guard let commandBuffer = queue.makeCommandBuffer() else { return }
        if synchronizesWithLayerChanges {
            layer.presentsWithTransaction = true
            commandBuffer.commit()
            commandBuffer.waitUntilScheduled()
            drawable.present()
        } else {
            layer.presentsWithTransaction = false
            commandBuffer.present(drawable)
            commandBuffer.commit()
        }
        let committed = clock.now
        stages.append(
            MetalFrameStages(
                drawableWaitMs: milliseconds(from: start, to: drawableReady),
                renderMs: milliseconds(from: drawableReady, to: rendered),
                commitMs: milliseconds(from: rendered, to: committed)))
    }

    private func milliseconds(from start: ContinuousClock.Instant, to end: ContinuousClock.Instant) -> Double {
        let parts = (end - start).components
        return Double(parts.seconds) * 1000 + Double(parts.attoseconds) / 1e15
    }
}
#endif
