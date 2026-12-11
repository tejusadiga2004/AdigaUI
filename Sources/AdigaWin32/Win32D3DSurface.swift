// Direct3D 12 presentation for the Win32 host: a `PictureSurface` that draws each picture on the GPU into the window's
// swap chain. The CPU path is `Win32Surface`. Windows only; the file compiles to nothing elsewhere.

#if os(Windows)
import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import AdigaRenderer
import AdigaSkia

/// A `PictureSurface` that renders pictures with Direct3D 12 and presents them to the window.
///
/// Pictures are sent through `present(picture:width:height:background:)`. `present(_:)` does nothing, as on the Metal
/// surface. Main thread only: `AppRuntime` calls it from the main actor.
public final class Win32D3DSurface: PictureSurface, @unchecked Sendable {
    public let descriptor: NativeSurfaceDescriptor
    private let renderer: SkiaD3DRenderer
    /// The DirectComposition tree, when the window was made with native visuals (`Win32Presentation.d3d12Layered`).
    let composition: SkiaD3DComposition?
    /// The handle of each attached native visual, by `NativeWidget` id.
    private var visuals: [String: Int32] = [:]
    /// Whether placements wait for a commit. The frame's present is followed by one, so both reach the screen together.
    private var needsCommit = false
    /// Called with a native widget's rectangle in device pixels (origin at the window's top left) each time it is
    /// placed, so the content can size its swap chain to it.
    public var onNativeLayerPlaced: (@MainActor (String, Rect) -> Void)?

    init(renderer: SkiaD3DRenderer, descriptor: NativeSurfaceDescriptor, composition: SkiaD3DComposition? = nil) {
        self.renderer = renderer
        self.descriptor = descriptor
        self.composition = composition
    }

    /// The `IDCompositionDevice` to create native visuals with, or nil without native-visual support.
    public var compositionDevice: UnsafeMutableRawPointer? { composition?.device }

    /// Puts `visual` beneath the frame and keys it by `id`, the id of the `NativeWidget` that places it. Returns false
    /// without native-visual support or when DirectComposition refuses it. Replaces a visual already under `id`.
    @discardableResult
    public func attachNativeVisual(_ visual: UnsafeMutableRawPointer, id: String) -> Bool {
        guard let composition, let handle = composition.attach(visual: visual) else { return false }
        detachNativeVisual(id: id)
        visuals[id] = handle
        // Hidden until a widget with this id places it.
        composition.place(handle, origin: .zero, clip: nil)
        needsCommit = true
        return true
    }

    /// Removes the visual attached under `id`, if any.
    public func detachNativeVisual(id: String) {
        guard let handle = visuals.removeValue(forKey: id) else { return }
        composition?.detach(handle)
        needsCommit = true
    }

    /// Places each attached visual at its widget's rectangle (`scale` device pixels per point), and hides the ones with
    /// no widget. The changes are committed after this frame's present.
    @MainActor
    func setNativeLayers(_ layers: [NativeLayerDescriptor], scale: Double) {
        guard let composition else { return }
        var placed = Set<String>()
        for layer in layers {
            guard let handle = visuals[layer.id] else { continue }
            guard let visible = layer.visibleRect else { continue }  // fully clipped: left hidden below
            let rect = Rect(
                left: layer.rect.left * scale, top: layer.rect.top * scale,
                right: layer.rect.right * scale, bottom: layer.rect.bottom * scale)
            // The clip is in the visual's own coordinates: the visible part, relative to the widget's corner.
            let clip = Rect(
                left: (visible.left - layer.rect.left) * scale, top: (visible.top - layer.rect.top) * scale,
                right: (visible.right - layer.rect.left) * scale, bottom: (visible.bottom - layer.rect.top) * scale)
            composition.place(handle, origin: Offset(dx: rect.left, dy: rect.top), clip: clip)
            onNativeLayerPlaced?(layer.id, rect)
            placed.insert(layer.id)
        }
        for (id, handle) in visuals where !placed.contains(id) {
            composition.place(handle, origin: .zero, clip: nil)
        }
        needsCommit = true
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
        // After the present, so the placements and the new frame are applied together.
        if needsCommit {
            composition?.commit()
            needsCommit = false
        }
    }
}
#endif
