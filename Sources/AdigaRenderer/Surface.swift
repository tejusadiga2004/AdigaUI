import AdigaFoundation
import AdigaGraphics

/// The kind of native target a surface draws into.
public enum NativeSurfaceKind: Hashable, Sendable {
    case headless
    case metalLayer
    /// A `CALayer` on macOS that receives CPU-rasterized images.
    case caLayer
    case win32Window
    case waylandSurface
    case x11Window
}

public struct NativeSurfaceDescriptor: Hashable, Sendable {
    public var kind: NativeSurfaceKind
    public var width: Int
    public var height: Int
    /// Device pixels per logical pixel.
    public var scale: Double

    public init(kind: NativeSurfaceKind, width: Int, height: Int, scale: Double = 1) {
        self.kind = kind
        self.width = width
        self.height = height
        self.scale = scale
    }
}

/// A destination a backend presents frames to. Embedders implement it for each native surface type.
public protocol RenderSurface: AnyObject, Sendable {
    var descriptor: NativeSurfaceDescriptor { get }
    func present(_ framebuffer: Framebuffer)
}

/// A surface that renders the picture itself, usually on the GPU, instead of receiving a rasterized framebuffer.
/// `AppRuntime` calls this instead of `RenderBackend.render` and `present(_:)` for such surfaces.
public protocol PictureSurface: RenderSurface {
    /// `picture` is already in device pixels. `width` and `height` are the device-pixel size. `background` is painted first.
    func present(picture: Picture, width: Int, height: Int, background: Color)
}
