import AdigaFoundation
import AdigaGraphics

/// Paints a decoded image. The box takes the image's pixel size in logical points, clamped to its constraints.
/// The image is then fitted into the box by `fit` and centered, and clipped to the box (Flutter's RenderImage).
///
/// Sampling is nearest-neighbour, and image edges are not anti-aliased.
/// Not yet: image decoding (PNG and JPEG), high-quality filtering, and repeat modes.
public final class RenderImage: RenderBox {
    /// The image to paint.
    public var image: RasterImage {
        didSet {
            if oldValue.width != image.width || oldValue.height != image.height {
                markNeedsLayout()
            }
            if oldValue != image {
                markNeedsPaint()
            }
        }
    }

    /// How the image scales into the box.
    public var fit: BoxFit {
        didSet {
            if oldValue != fit {
                markNeedsPaint()
            }
        }
    }

    /// Creates an image box that paints `image` scaled by `fit`.
    public init(image: RasterImage, fit: BoxFit = .contain) {
        self.image = image
        self.fit = fit
        super.init()
    }

    public override func performLayout(constraints: BoxConstraints) -> Size {
        constraints.constrain(Size(width: Double(image.width), height: Double(image.height)))
    }

    /// The rectangle, in the box's coordinates, that the image covers. For `cover` it extends past the box, which
    /// is why `paint` clips to the box.
    func destinationRect() -> Rect {
        let width = Double(image.width)
        let height = Double(image.height)
        guard width > 0, height > 0 else { return Rect.fromOriginSize(.zero, .zero) }
        let fitX = size.width / width
        let fitY = size.height / height
        let scaleX: Double
        let scaleY: Double
        switch fit {
        case .contain:
            scaleX = Swift.min(fitX, fitY)
            scaleY = scaleX
        case .cover:
            scaleX = Swift.max(fitX, fitY)
            scaleY = scaleX
        case .fill:
            scaleX = fitX
            scaleY = fitY
        case .none:
            scaleX = 1
            scaleY = 1
        }
        let scaledWidth = width * scaleX
        let scaledHeight = height * scaleY
        return Rect.fromOriginSize(
            Offset(dx: (size.width - scaledWidth) / 2, dy: (size.height - scaledHeight) / 2),
            Size(width: scaledWidth, height: scaledHeight))
    }

    public override func paint(into canvas: inout Canvas, offset: Offset) {
        guard image.width > 0, image.height > 0 else { return }
        canvas.save()
        canvas.clipRect(Rect.fromOriginSize(offset, size))
        canvas.drawImage(image, in: destinationRect().translated(by: offset))
        canvas.restore()
    }
}
