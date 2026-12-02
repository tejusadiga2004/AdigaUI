import AdigaGraphics

/// Paints a decoded image, fitted into its box by `fit` (Flutter's Image). See `RenderImage`.
///
/// Without an explicit size the image takes its own pixel size, clamped to the parent's constraints.
/// Wrap it in a `SizedBox` to set the size. `repeat` and `filterQuality` take effect on the Skia backend only.
public struct Image: LeafRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The image to paint.
    public var image: RasterImage
    /// How the image scales into its box.
    public var fit: BoxFit
    /// How the image is repeated across the box. Tiles are the size `fit` gives the image.
    public var repeatMode: ImageRepeat
    /// How smoothly the image is sampled.
    public var filterQuality: ImageFilterQuality

    /// Creates an image widget.
    public init(
        key: Key? = nil,
        image: RasterImage,
        fit: BoxFit = .contain,
        repeatMode: ImageRepeat = .noRepeat,
        filterQuality: ImageFilterQuality = .nearest
    ) {
        self.key = key
        self.image = image
        self.fit = fit
        self.repeatMode = repeatMode
        self.filterQuality = filterQuality
    }

    /// Creates a `RenderImage` with these settings.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderImage(image: image, fit: fit, repeatMode: repeatMode, filterQuality: filterQuality)
    }

    /// Pushes the settings into an existing `RenderImage`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let box = renderObject as? RenderImage else { return }
        box.image = image
        box.fit = fit
        box.repeatMode = repeatMode
        box.filterQuality = filterQuality
    }
}
