// SkiaMetalRenderer: GPU drawing of pictures with Skia's Metal backend (E10-S2-T1).
//
// M1 scope. This renderer draws into a caller-owned texture and submits the work to the caller's queue. It presents
// nothing: the caller presents its own drawable on the same queue afterwards. The GPU path is macOS only; on other
// platforms this file compiles to nothing. Draw commands are executed by `SkiaBackend.execute(_:on:)`, the same code
// the raster path uses, so the two paths share one drawing implementation.

#if os(macOS)
import AdigaFoundation
import AdigaGraphics
import CSkia
import Metal

/// Draws pictures on the GPU with Skia's Metal backend (E10-S2-T1). Create once per device and queue.
public final class SkiaMetalRenderer: @unchecked Sendable {
    /// Ganesh Metal context. Owned by this object and destroyed in `deinit`.
    private let context: OpaquePointer

    /// Creates the Skia Metal context for `device` and `queue`. Returns nil if Skia cannot create it.
    /// The Metal objects are not stored: the shim retains them for the context's lifetime.
    public init?(device: any MTLDevice, queue: any MTLCommandQueue) {
        let devicePointer = Unmanaged.passUnretained(device as AnyObject).toOpaque()
        let queuePointer = Unmanaged.passUnretained(queue as AnyObject).toOpaque()
        guard let context = adiga_skia_metal_context_create(devicePointer, queuePointer) else {
            return nil
        }
        self.context = context
    }

    deinit {
        adiga_skia_metal_context_destroy(context)
    }

    /// Draws `picture` over a solid `background` into `texture` (BGRA8Unorm render target; its width and height
    /// give the canvas size) and submits the work to the queue. Returns false if the texture or canvas cannot be used.
    /// Does not present anything: the caller presents its drawable on the same queue afterwards.
    @discardableResult
    public func render(_ picture: Picture, background: Color, into texture: any MTLTexture) -> Bool {
        let width = texture.width
        let height = texture.height
        guard width > 0, height > 0 else { return false }
        let texturePointer = Unmanaged.passUnretained(texture as AnyObject).toOpaque()
        guard
            let canvas = adiga_skia_metal_canvas_create(
                context, texturePointer, Int32(width), Int32(height))
        else {
            return false
        }
        defer { adiga_skia_canvas_destroy(canvas) }
        SkiaBackend.execute(.drawColor(background), on: canvas)
        for command in picture.commands {
            SkiaBackend.execute(command, on: canvas)
        }
        return adiga_skia_canvas_flush(canvas) == 0
    }
}
#endif
