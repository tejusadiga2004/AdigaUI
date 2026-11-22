import AdigaGraphics

/// Paints a decoded image, fitted into its box by `fit` (Flutter's Image). See `RenderImage`.
///
/// Without an explicit size the image takes its own pixel size, clamped to the parent's constraints.
/// Wrap it in a `SizedBox` to set the size.
public struct Image: LeafRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The image to paint.
    public var image: RasterImage
    /// How the image scales into its box.
    public var fit: BoxFit

    /// Creates an image widget.
    public init(key: Key? = nil, image: RasterImage, fit: BoxFit = .contain) {
        self.key = key
        self.image = image
        self.fit = fit
    }

    /// Creates a `RenderImage` with this image and fit.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderImage(image: image, fit: fit)
    }

    /// Pushes the image and fit into an existing `RenderImage`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let box = renderObject as? RenderImage else { return }
        box.image = image
        box.fit = fit
    }
}
