// Direct3D 12 presentation for the Win32 host: a `PictureSurface` that draws each picture on the GPU into the window's
// swap chain. The CPU path is `Win32Surface`. Windows only; the file compiles to nothing elsewhere.

#if os(Windows)
import AdigaFoundation
import AdigaGraphics
import AdigaRenderer
import AdigaSkia

/// A `PictureSurface` that renders pictures with Direct3D 12 and presents them to the window.
///
/// Pictures are sent through `present(picture:width:height:background:)`. `present(_:)` does nothing, as on the Metal
/// surface. Main thread only: `AppRuntime` calls it from the main actor.
public final class Win32D3DSurface: PictureSurface, @unchecked Sendable {
    public let descriptor: NativeSurfaceDescriptor
    private let renderer: SkiaD3DRenderer

    init(renderer: SkiaD3DRenderer, descriptor: NativeSurfaceDescriptor) {
        self.renderer = renderer
        self.descriptor = descriptor
    }

    /// GPU milliseconds of the frames whose timestamps were read, oldest first.
    public var gpuMilliseconds: [Double] { renderer.gpuMilliseconds }

    /// Debug: simulate a device loss every Nth frame (0 is off). See `SkiaD3DRenderer.simulatedLossInterval`.
    public var simulatedLossInterval: Int {
        get { renderer.simulatedLossInterval }
        set { renderer.simulatedLossInterval = newValue }
    }

    /// How many times the presenter was rebuilt after a loss.
    public var rebuildCount: Int { renderer.rebuildCount }

    /// Does nothing. The Direct3D surface takes pictures through `present(picture:width:height:background:)`.
    public func present(_ framebuffer: Framebuffer) {}

    /// Draws `picture` into the swap chain at `width` x `height` device pixels and presents it.
    public func present(picture: AdigaGraphics.Picture, width: Int, height: Int, background: Color) {
        renderer.render(picture, background: background, width: width, height: height)
    }
}
#endif
