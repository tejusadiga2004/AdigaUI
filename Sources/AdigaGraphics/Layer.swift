import AdigaFoundation

/// A compositing tree (Flutter's layer tree, minimal form).
/// `flatten()` turns it into one `Picture` by replaying transforms, clips and effects in order.
public enum Layer: Sendable {
    case picture(Picture)
    case offset(Offset, [Layer])
    case clip(Rect, [Layer])
    case clipRRect(RRect, [Layer])
    case clipPath(Path, [Layer])
    /// Opacity, color filter and image filter applied to the children as one layer.
    case effects(LayerEffects, [Layer])
    /// Children drawn under an affine transform (post-multiplied onto the current matrix).
    case transform(Matrix4, [Layer])

    public static func opacity(_ opacity: Double, _ children: [Layer]) -> Layer {
        .effects(LayerEffects(opacity: opacity), children)
    }

    /// Children are blurred over what is already painted beneath the layer. Recorded now; the software backend ignores it.
    public static func backdrop(_ filter: ImageFilter, _ children: [Layer]) -> Layer {
        .effects(LayerEffects(backdropFilter: filter), children)
    }

    public func flatten() -> Picture {
        var canvas = Canvas()
        emit(into: &canvas)
        return canvas.finish()
    }

    func emit(into canvas: inout Canvas) {
        switch self {
        case .picture(let picture):
            canvas.draw(picture)
        case .offset(let offset, let children):
            canvas.save()
            canvas.translate(offset)
            for child in children { child.emit(into: &canvas) }
            canvas.restore()
        case .clip(let rect, let children):
            canvas.save()
            canvas.clipRect(rect)
            for child in children { child.emit(into: &canvas) }
            canvas.restore()
        case .clipRRect(let rrect, let children):
            canvas.save()
            canvas.clipRRect(rrect)
            for child in children { child.emit(into: &canvas) }
            canvas.restore()
        case .clipPath(let path, let children):
            canvas.save()
            canvas.clipPath(path)
            for child in children { child.emit(into: &canvas) }
            canvas.restore()
        case .effects(let effects, let children):
            canvas.saveLayer(effects)
            for child in children { child.emit(into: &canvas) }
            canvas.restore()
        case .transform(let matrix, let children):
            canvas.save()
            canvas.transform(matrix)
            for child in children { child.emit(into: &canvas) }
            canvas.restore()
        }
    }
}
