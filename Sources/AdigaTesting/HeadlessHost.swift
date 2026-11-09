import AdigaFoundation
import AdigaGraphics
import AdigaRenderer
import AdigaSoftware

/// Renders frames into memory with no window or GPU, for tests and CI.
public struct HeadlessHost: Sendable {
    public let width: Int
    public let height: Int
    public let background: Color
    public let backend: any RenderBackend

    public init(width: Int, height: Int, background: Color = .white, backend: any RenderBackend = SoftwareBackend()) {
        self.width = width
        self.height = height
        self.background = background
        self.backend = backend
    }

    public func renderFrame(_ picture: Picture) -> Framebuffer {
        var framebuffer = Framebuffer(width: width, height: height, fill: background)
        backend.render(picture, into: &framebuffer)
        return framebuffer
    }

    public func renderFrame(_ layer: Layer) -> Framebuffer {
        renderFrame(layer.flatten())
    }
}
