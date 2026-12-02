import AdigaFoundation
import AdigaGraphics

/// Paints a decoded image. The box takes the image's pixel size in logical points, clamped to its constraints.
/// The image is then fitted into the box by `fit` and centered, and clipped to the box (Flutter's RenderImage).
///
/// Sampling is nearest-neighbour by default, and image edges are not anti-aliased. `filterQuality` and `repeat` change
/// that on the Skia backend only: the software backend draws one nearest-neighbour copy. The default values keep the
/// original drawing path, so existing output does not change.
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

    /// How the image is repeated across the box. Tiles are the size `fit` gives the image.
    public var repeatMode: ImageRepeat {
        didSet {
            if oldValue != repeatMode {
                markNeedsPaint()
            }
        }
    }

    /// How smoothly the image is sampled.
    public var filterQuality: ImageFilterQuality {
        didSet {
            if oldValue != filterQuality {
                markNeedsPaint()
            }
        }
    }

    /// Creates an image box that paints `image` scaled by `fit`.
    public init(
        image: RasterImage,
        fit: BoxFit = .contain,
        repeatMode: ImageRepeat = .noRepeat,
        filterQuality: ImageFilterQuality = .nearest
    ) {
        self.image = image
        self.fit = fit
        self.repeatMode = repeatMode
        self.filterQuality = filterQuality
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
        case .scaleDown:
            scaleX = Swift.min(1, Swift.min(fitX, fitY))
            scaleY = scaleX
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
        let tile = destinationRect().translated(by: offset)
        if repeatMode == .noRepeat && filterQuality == .nearest {
            canvas.drawImage(image, in: tile)
        } else {
            let box = Rect.fromOriginSize(offset, size)
            // Repeating along one axis keeps the tile's position on the other axis, so one row or column is painted.
            let area: Rect
            switch repeatMode {
            case .noRepeat:
                area = tile
            case .repeatX:
                area = Rect.fromLTWH(box.left, tile.top, box.width, tile.height)
            case .repeatY:
                area = Rect.fromLTWH(tile.left, box.top, tile.width, box.height)
            case .repeatXY:
                area = box
            }
            canvas.drawImageTiled(image, tile: tile, area: area, repetition: repeatMode, quality: filterQuality)
        }
        canvas.restore()
    }
}
