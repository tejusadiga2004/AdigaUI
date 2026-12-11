// SkiaD3DComposition: a DirectComposition tree for one window (Windows).
//
// The framework's frame is a composition swap chain with premultiplied alpha, set as the content of the top visual.
// Native visuals, made by the embedder from this tree's device, sit beneath it. Where the frame is transparent (the
// hole a `NativeWidget` cuts), they show through. The file compiles to nothing elsewhere.

#if os(Windows)
import AdigaFoundation
import CSkia

/// The DirectComposition device, target and visual tree of a window. Main thread only.
public final class SkiaD3DComposition: @unchecked Sendable {
    let handle: OpaquePointer

    /// Creates the tree for `window` (an HWND). Returns nil when DirectComposition is unavailable.
    public init?(window: UnsafeMutableRawPointer) {
        guard let handle = adiga_dcomp_create(window) else { return nil }
        self.handle = handle
    }

    deinit {
        adiga_dcomp_destroy(handle)
    }

    /// The `IDCompositionDevice`. Create native visuals with it, and pass them to `attach(visual:)`. Valid while this
    /// object lives; not reference counted by the call.
    public var device: UnsafeMutableRawPointer? { adiga_dcomp_device(handle) }

    /// Puts `visual` (an `IDCompositionVisual` made by `device`) beneath the framework's visual. Returns a handle for
    /// `place` and `detach`, or nil on failure.
    public func attach(visual: UnsafeMutableRawPointer) -> Int32? {
        let result = adiga_dcomp_attach_visual(handle, visual)
        return result > 0 ? result : nil
    }

    /// Removes a native visual.
    public func detach(_ visual: Int32) {
        adiga_dcomp_detach_visual(handle, visual)
    }

    /// Moves a native visual to `origin` and clips it to `clip`, in device pixels. `clip` is in the visual's own
    /// coordinates. Nil hides it. Takes effect at the next `commit`.
    public func place(_ visual: Int32, origin: Offset, clip: Rect?) {
        guard let clip else {
            adiga_dcomp_place_visual(handle, visual, 0, 0, 0, 0, 0, 0, 0)
            return
        }
        adiga_dcomp_place_visual(
            handle, visual, Float(origin.dx), Float(origin.dy), Float(clip.left), Float(clip.top), Float(clip.right),
            Float(clip.bottom), 1)
    }

    /// Applies the placements. Call it right after the frame's present.
    public func commit() {
        _ = adiga_dcomp_commit(handle)
    }
}
#endif
