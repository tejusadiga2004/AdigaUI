// SkiaD3DRenderer: GPU presentation of pictures with Skia's Direct3D 12 backend (Windows).
//
// The renderer owns a presenter from the CSkia shim: a D3D12 device and queue, a DXGI swap chain on the window, and an
// offscreen target. `render` draws the picture into the target and presents it with one call. Draw commands are
// executed by `SkiaBackend.execute(_:on:)`, the same code the raster and Metal paths use. Windows only; the file
// compiles to nothing elsewhere.

#if os(Windows)
import AdigaFoundation
import AdigaGraphics
import CSkia
import Synchronization

/// Draws pictures on the GPU with Skia's Direct3D 12 backend and presents them to a window. Main thread only.
public final class SkiaD3DRenderer: @unchecked Sendable {
    /// The window the presenter draws into. Kept so the presenter can be rebuilt after a device loss.
    private let window: UnsafeMutableRawPointer
    /// The DirectComposition tree when native visuals sit beneath the frame, or nil for a plain window swap chain.
    private let composition: SkiaD3DComposition?
    /// The CSkia presenter. Nil after a device loss until the next frame rebuilds it. Destroyed in `deinit`.
    private var presenter: OpaquePointer?
    /// GPU milliseconds of each frame whose timestamps were read, oldest first. Filled on the main thread.
    private let gpuSamples = Mutex<[Double]>([])
    private var lastGpuSample: Double = -1
    private var frameCount = 0

    /// Debug: when above zero, every Nth frame is treated as a device loss after it is drawn, so the rebuild path runs
    /// on a machine that keeps its GPU. Zero (the default) turns it off. It exercises the same code as a real loss; it
    /// does not test detection of a removed device.
    public var simulatedLossInterval = 0

    /// How many times the presenter was built again after a loss (real or simulated). Zero until the first one.
    public private(set) var rebuildCount = 0

    /// True for the frames that simulate a device loss at `interval` (every `interval`th frame, counting from 1).
    static func simulatesLoss(frame: Int, interval: Int) -> Bool {
        interval > 0 && frame > 0 && frame % interval == 0
    }

    /// Creates the presenter for `window` (an HWND) with an initial size in device pixels. Returns nil if Direct3D 12
    /// or the Skia context cannot be created on this machine.
    /// With a `composition`, the frame is a premultiplied-alpha swap chain on its top visual, so native visuals beneath
    /// show through the transparent parts.
    public init?(
        window: UnsafeMutableRawPointer, width: Int, height: Int, composition: SkiaD3DComposition? = nil
    ) {
        self.window = window
        self.composition = composition
        guard let presenter = Self.makePresenter(window, composition, width, height) else {
            return nil
        }
        self.presenter = presenter
    }

    private static func makePresenter(
        _ window: UnsafeMutableRawPointer, _ composition: SkiaD3DComposition?, _ width: Int, _ height: Int
    ) -> OpaquePointer? {
        if let composition {
            return adiga_d3d_presenter_create_composition(nil, composition.handle, Int32(width), Int32(height))
        }
        return adiga_d3d_presenter_create(window, Int32(width), Int32(height))
    }

    /// GPU milliseconds of the frames read so far, oldest first.
    public var gpuMilliseconds: [Double] { gpuSamples.withLock { $0 } }

    deinit {
        if let presenter {
            adiga_d3d_presenter_destroy(presenter)
        }
    }

    /// Draws `picture` over a solid `background` at `width` x `height` device pixels and presents it. Returns false
    /// when the frame could not be drawn or presented.
    @discardableResult
    public func render(_ picture: AdigaGraphics.Picture, background: Color, width: Int, height: Int) -> Bool {
        guard width > 0, height > 0 else { return false }
        guard let presenter = currentPresenter(width: width, height: height) else { return false }
        guard let canvas = adiga_d3d_presenter_begin(presenter, Int32(width), Int32(height)) else {
            return false
        }
        // Timing is read by the presenter in `begin`, so a new value shows up here one or more frames late.
        let gpuMs = adiga_d3d_presenter_last_gpu_ms(presenter)
        if gpuMs >= 0, gpuMs != lastGpuSample {
            lastGpuSample = gpuMs
            gpuSamples.withLock { $0.append(gpuMs) }
        }
        SkiaBackend.execute(.drawColor(background), on: canvas)
        for command in picture.commands {
            SkiaBackend.execute(command, on: canvas)
        }
        // `end` releases the canvas itself, so it is not destroyed here.
        let status = adiga_d3d_presenter_end(presenter, canvas)
        frameCount += 1
        let simulated = Self.simulatesLoss(frame: frameCount, interval: simulatedLossInterval)
        if status == -2 || simulated {
            // The device or swap chain failed, for example because the device was removed, or a loss is simulated.
            // The frame is lost (or, when simulated, already shown); the next frame builds a new presenter.
            adiga_d3d_presenter_destroy(presenter)
            self.presenter = nil
            lastGpuSample = -1
            return status == 0 && !simulated
        }
        return status == 0
    }

    /// The live presenter, created again when it was dropped after a device loss.
    private func currentPresenter(width: Int, height: Int) -> OpaquePointer? {
        if let presenter { return presenter }
        guard let created = Self.makePresenter(window, composition, width, height) else { return nil }
        presenter = created
        rebuildCount += 1
        return created
    }
}
#endif
